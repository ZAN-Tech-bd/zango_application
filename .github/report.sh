#!/usr/bin/env bash
# Puts the end of the build log on the run page when a job fails.
[ -f "$GITHUB_WORKSPACE/build.log" ] || exit 0
msg=$(grep -v '^\s*$' "$GITHUB_WORKSPACE/build.log" | tail -n 40 | sed 's/%/%25/g' | awk '{printf "%s%%0A", $0}')
echo "::error::$msg"
