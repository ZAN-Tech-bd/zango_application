#!/usr/bin/env bash
# Installs the pinned Flutter from source, so that x64 and ARM64 runners work the same way.
set -euo pipefail
git clone --quiet --depth 1 --branch 3.47.6 https://github.com/flutter/flutter.git "$RUNNER_TEMP/flutter"
echo "$RUNNER_TEMP/flutter/bin" >> "$GITHUB_PATH"
