#!/usr/bin/env bash
set -euo pipefail
java -version
# Warm Gradle dependency/build cache once at prebuild time (free).
if command -v gradle >/dev/null; then gradle --version; fi
echo "AEGIS devcontainer ready. Android SDK/emulator run in CI only."
