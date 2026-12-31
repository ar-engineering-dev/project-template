#!/usr/bin/env bash
# Adopt template into an existing repo: AGENTS.md + .github templates only.
# Never overwrites existing files or code; existing CI untouched.
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"
DST="${1:?usage: adopt.sh /path/to/repo}"
[ -d "$DST" ] || { echo "not a directory: $DST" >&2; exit 1; }
for f in AGENTS.md .github/pull_request_template.md \
         .github/ISSUE_TEMPLATE/bug_report.md \
         .github/ISSUE_TEMPLATE/feature_request.md \
         .github/dependabot.yml .pre-commit-config.yaml \
         .devcontainer/devcontainer.json .devcontainer/post-create.sh; do
  if [ -e "$DST/$f" ]; then echo "skip (exists): $f";
  else mkdir -p "$DST/$(dirname "$f")"; cp "$SRC/$f" "$DST/$f"; echo "added: $f"; fi
done
echo "done: $DST (CI and code untouched)"
