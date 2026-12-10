#!/bin/bash
# ci-retry.sh <attempts> <pause seconds> <log> -- <command...>: runs a network-bound setup command of the hosted gate and
# live-pointer jobs (the package resolve, `make resolve-pins`) up to <attempts> times, <pause seconds> apart, its output
# appended to <log> (ADR 2026-12-10-gate-job-green-when-the-workflow-started). Prints one line per attempt and, after a
# failed one, the log's last lines. The local gate, the pre-push hook and make release do not use it.
# Exit: 0 when an attempt passed; the last attempt's exit otherwise; 64 wrong arguments.
set -uo pipefail

readonly tail_lines=20 # lines of the log shown after a failed attempt

[ "$#" -ge 5 ] && [[ $1 =~ ^[1-9][0-9]*$ ]] && [[ $2 =~ ^[0-9]+$ ]] && [ "$4" = -- ] || {
    echo "usage: scripts/ci-retry.sh <attempts> <pause seconds> <log> -- <command...>" >&2
    exit 64
}
attempts=$1 pause=$2 log=$3
shift 4
mkdir -p "$(dirname "$log")" || exit 64
status=0
for ((attempt = 1; attempt <= attempts; attempt++)); do
    echo "==== attempt $attempt of $attempts: $* ($(date '+%F %T'))" >> "$log"
    "$@" >> "$log" 2>&1 && { echo "ci-retry: attempt $attempt of $attempts passed: $*"; exit 0; }
    status=$?
    echo "ci-retry: attempt $attempt of $attempts failed (exit $status): $*"
    tail -n "$tail_lines" "$log"
    if [ "$attempt" -lt "$attempts" ]; then sleep "$pause"; fi
done
exit "$status"
