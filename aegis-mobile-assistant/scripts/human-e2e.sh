#!/usr/bin/env bash
# Human-like real E2E gate (docs/human-e2e.md): drive the real APK on
# a Pixel-profile emulator/device as a user, assert visible outcome,
# and keep evidence. The owner is never the tester; CI green alone
# (unit tests / compile) does not pass this gate.
#
# Scenarios (androidTest, real app + service + overlay, fake STT/TTS
# only -- no microphone, no owner voice):
#   VirtualizedVoiceEnvTest  ambient ignored, wake command stored +
#                            confirmed, overlay draggable/snaps,
#                            touch-through, hides leaving no window;
#                            TTS echo + partial storm + errors 11/7.
#   HumanE2eEmulatorTest     Sherpa opt-in licence gate + Vosk
#                            fallback without model, overlay never
#                            traps touches, settings launch + tap.
#   VoicePermission*         mic denied => no crash, no FGS loop.
#
# Requires: adb with exactly one booted device/emulator (the GitHub
# workflow boots API 35 / pixel_8; locally boot an AVD first), JDK 17
# + Android SDK, gradle or ./gradlew. Fails loudly without a device
# or without screenshot evidence -- never a silent pass.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p e2e-artifacts
evidence=e2e-artifacts/evidence.md
{
  echo "# Human E2E evidence"
  echo "- started: $(date -u +%FT%TZ)"
  echo "- commit: ${GITHUB_SHA:-local}"
} > "$evidence"
fail() { echo "FAIL: $*" | tee -a "$evidence" e2e-artifacts/FAIL.txt; exit 1; }
command -v adb >/dev/null || fail "adb not found (boot an emulator / install platform-tools)"
devices=$(adb devices | awk 'NR>1 && $2=="device" {print $1}')
[ -n "$devices" ] || fail "no booted emulator/device for adb"
[ "$(printf '%s\n' "$devices" | wc -l)" -eq 1 ] || fail "expected exactly one device, got: $devices"
{
  echo "- device: $devices"
  echo "- model: $(adb shell getprop ro.product.model | tr -d '\r')"
  echo "- android: $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"
} >> "$evidence"
adb wait-for-device
[ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = "1" ] || fail "device not boot-completed"
GRADLE=gradle
[ -x ./gradlew ] && GRADLE=./gradlew
command -v "$GRADLE" >/dev/null || [ -x "$GRADLE" ] || fail "gradle/gradlew not found"
# Phase 1 fresh-install no-mic test first (revoking kills process),
# then every remaining instrumented scenario in one invocation.
"$GRADLE" connectedDebugAndroidTest --build-cache --parallel --stacktrace \
  -Pandroid.testInstrumentationRunnerArguments.class=com.arengineering.aegis.VoiceWithoutMicPermissionEspressoTest \
  2>&1 | tee e2e-artifacts/connected-phase1.log
"$GRADLE" connectedDebugAndroidTest --build-cache --parallel --stacktrace \
  -Pandroid.testInstrumentationRunnerArguments.notClass=com.arengineering.aegis.VoiceWithoutMicPermissionEspressoTest \
  2>&1 | tee e2e-artifacts/connected-phase2.log
mkdir -p e2e-artifacts/screenshots
adb pull /sdcard/Android/data/com.arengineering.aegis/files/aegis-screenshots/. \
  e2e-artifacts/screenshots/ || true
shots=$(find e2e-artifacts/screenshots -name '*.png' | wc -l)
echo "- screenshots: $shots" >> "$evidence"
find e2e-artifacts/screenshots -name '*.png' -printf '- %f\n' >> "$evidence" || true
[ "$shots" -ge 3 ] || fail "screenshot evidence missing (got $shots, want >=3)"
for required in 02-overlay-after-wake-command.png 06-human-e2e-settings-avatar.png; do
  [ -s "e2e-artifacts/screenshots/$required" ] || fail "required screenshot missing: $required"
done
now=$(date +%s)
for png in e2e-artifacts/screenshots/*.png; do
  mtime=$(stat -c %Y "$png")
  [ $((now - mtime)) -lt 3600 ] || fail "stale screenshot evidence: $png"
done
{
  echo "- finished: $(date -u +%FT%TZ)"
  echo "- result: PASS (scenarios above, screenshots asserted)"
} >> "$evidence"
cat "$evidence"
