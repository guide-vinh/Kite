#!/bin/sh
# Fail if a build/test log contains any "warning:" line other than the approved exceptions
# listed (one extended regex per line) in scripts/allowed-warnings.txt. See docs/DECISIONS.md.
# Usage: scripts/check-warnings.sh <log> <allowlist>

log=$1
allowlist=$2
unexpected=$(grep -E 'warning:' "$log" | grep -vEf "$allowlist")
if [ -n "$unexpected" ]; then
    echo "check-warnings: unexpected warnings in $log:" >&2
    printf '%s\n' "$unexpected" >&2
    exit 1
fi
echo "check-warnings: $(grep -cE 'warning:' "$log") warning line(s), all approved exceptions"
