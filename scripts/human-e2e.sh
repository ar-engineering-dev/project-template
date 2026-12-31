#!/usr/bin/env bash
set -euo pipefail
test -f .github/workflows/human-e2e.yml
test -f .github/workflows/ci.yml
test -f AGENTS.md
bash -n scripts/adopt.sh
grep -q 'scripts/human-e2e.sh' .github/workflows/human-e2e.yml
echo 'HUMAN_E2E_TEMPLATE_OK'
