#!/usr/bin/env bash
# Human-like real E2E gate (docs/human-e2e.md). Drives the REAL artifact
# as a user and asserts a visible outcome; never a silent/stub pass.
# Auto-detect order (first match wins):
#   1. e2e/human-e2e.{sh,mjs,py}  project scenarios (preferred)
#   2. playwright.config.*        npx playwright test
#   3. package.json test:e2e|e2e  npm run <script>
#   4. Android gradle+androidTest connectedDebugAndroidTest on the
#      one booted adb emulator/device (workflow boots it)
#   5. HUMAN_E2E_URL              black-box fetch x2, assert 200+title
#                                 (+ HUMAN_E2E_EXPECT substring if set)
#   6. index.html                 serve statically, same assertions
# No match => FAIL with instructions. Evidence: e2e-artifacts/.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p e2e-artifacts
evidence=e2e-artifacts/evidence.md
{ echo "# Human E2E evidence"; echo "- started: $(date -u +%FT%TZ)"
  echo "- commit: ${GITHUB_SHA:-local}"; } > "$evidence"
fail() { echo "FAIL: $*" | tee -a "$evidence" e2e-artifacts/FAIL.txt; exit 1; }
pass() { echo "- route: $1" >> "$evidence"
  echo "- finished: $(date -u +%FT%TZ)" >> "$evidence"
  echo "- result: PASS ($1)" >> "$evidence"; cat "$evidence"; exit 0; }

for f in e2e/human-e2e.sh e2e/human-e2e.mjs e2e/human-e2e.py; do
  [ -f "$f" ] || continue
  case "$f" in *.sh) bash "$f";; *.mjs) node "$f";; *.py) python3 "$f";; esac \
    2>&1 | tee e2e-artifacts/custom.log
  [ -n "$(find e2e-artifacts -type f ! -name evidence.md ! -name custom.log -newer "$evidence" 2>/dev/null)" ] \
    || fail "custom scenarios passed but produced no fresh evidence in e2e-artifacts/"
  pass "custom $f"
done

if ls playwright.config.* >/dev/null 2>&1; then
  npx --yes playwright test 2>&1 | tee e2e-artifacts/playwright.log
  pass "playwright"
fi

if [ -f package.json ] && command -v node >/dev/null; then
  s=$(node -e 'const p=require("./package.json");console.log(p.scripts?.["test:e2e"]?"test:e2e":p.scripts?.e2e?"e2e":"")')
  if [ -n "$s" ]; then npm run "$s" 2>&1 | tee e2e-artifacts/npm-e2e.log; pass "npm $s"; fi
fi

if { [ -x ./gradlew ] || [ -f build.gradle.kts ] || [ -f app/build.gradle.kts ]; } \
   && find . \( -path '*/src/androidTest/*.kt' -o -path '*/src/androidTest/*.java' \) | grep -q .; then
  command -v adb >/dev/null || fail "Android project: adb/emulator required"
  n=$(adb devices | awk 'NR>1 && $2=="device"' | wc -l)
  [ "$n" -eq 1 ] || fail "Android project: expected 1 booted emulator, got $n"
  G=gradle; [ -x ./gradlew ] && G=./gradlew
  "$G" connectedDebugAndroidTest --stacktrace 2>&1 | tee e2e-artifacts/android.log
  pass "android connectedDebugAndroidTest"
fi

check_url() {
  for i in 1 2; do
    code=$(curl -sS -o "e2e-artifacts/page-$i.html" -w '%{http_code}' --max-time 30 "$1") \
      || fail "$2 fetch $i failed"
    [ "$code" = 200 ] || fail "$2 fetch $i HTTP $code"
    grep -qi '<title>[^<]*[^<[:space:]][^<]*</title>' "e2e-artifacts/page-$i.html" \
      || fail "$2 fetch $i: no non-empty <title> (blank/broken page?)"
    [ -z "${HUMAN_E2E_EXPECT:-}" ] || grep -qF "$HUMAN_E2E_EXPECT" "e2e-artifacts/page-$i.html" \
      || fail "$2 fetch $i: expected text not visible: $HUMAN_E2E_EXPECT"
  done
  t1=$(grep -oi '<title>[^<]*' e2e-artifacts/page-1.html | head -1)
  t2=$(grep -oi '<title>[^<]*' e2e-artifacts/page-2.html | head -1)
  [ "$t1" = "$t2" ] || fail "$2 title changed across reload: $t1 vs $t2"
  echo "- $2 $1 title=$t1 bytes=$(wc -c < e2e-artifacts/page-1.html)" >> "$evidence"
  pass "$2"
}
[ -n "${HUMAN_E2E_URL:-}" ] && check_url "$HUMAN_E2E_URL" "url"
if [ -f index.html ]; then
  port=$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')
  python3 -m http.server "$port" --bind 127.0.0.1 >e2e-artifacts/server.log 2>&1 &
  srv=$!; trap 'kill $srv 2>/dev/null || true' EXIT
  for _ in $(seq 1 50); do curl -sf -o /dev/null "http://127.0.0.1:$port/" && break; sleep 0.2; done
  check_url "http://127.0.0.1:$port/" "static-index"
fi
fail "no real artifact detected: add e2e/human-e2e.sh scenarios, Playwright config, npm test:e2e, Android androidTest, index.html, or set HUMAN_E2E_URL (docs/human-e2e.md)"
