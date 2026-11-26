#!/bin/sh
# Fail if a build/test log contains any "warning:" line other than the approved exceptions
# listed (one extended regex per line) in scripts/allowed-warnings.txt. See docs/decisions/ (make decisions).
# Usage: scripts/check-warnings.sh <log> <allowlist>
# Fails closed: a missing/empty argument or a missing/unreadable log or allowlist exits 2.

usage="usage: scripts/check-warnings.sh <log> <allowlist>"
if [ "$#" -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
    echo "check-warnings: $usage" >&2
    exit 2
fi
log=$1
allowlist=$2
if [ ! -f "$log" ] || [ ! -r "$log" ]; then
    echo "check-warnings: log file missing or unreadable: $log" >&2
    exit 2
fi
if [ ! -f "$allowlist" ] || [ ! -r "$allowlist" ]; then
    echo "check-warnings: allowlist missing or unreadable: $allowlist" >&2
    exit 2
fi
unexpected=$(grep -E 'warning:' "$log" | grep -vEf "$allowlist")
if [ -n "$unexpected" ]; then
    echo "check-warnings: unexpected warnings in $log:" >&2
    printf '%s\n' "$unexpected" >&2
    exit 1
fi
echo "check-warnings: $(grep -cE 'warning:' "$log") warning line(s), all approved exceptions"
