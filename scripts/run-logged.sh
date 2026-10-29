#!/bin/bash
# Run a command with stdout+stderr merged, show its output live, write it to a log (overwritten),
# and exit with the COMMAND's status (not tee's). macOS make 3.81 ignores .SHELLFLAGS, so
# `cmd 2>&1 | tee log` in a recipe would always return tee's status; this wrapper does not depend
# on make's shell flags. If the command succeeds but the log could not be written, tee's status
# is returned so a missing log never passes silently.
# Usage: scripts/run-logged.sh <log> -- <cmd> [args...]

usage() {
    echo "usage: $0 <log> -- <cmd> [args...]" >&2
    exit 2
}

[ "$#" -ge 3 ] || usage
log=$1
[ -n "$log" ] || usage
[ "$2" = "--" ] || usage
shift 2

mkdir -p "$(dirname "$log")" || exit 2
"$@" 2>&1 | tee "$log"
statuses=("${PIPESTATUS[@]}")
if [ "${statuses[0]}" -ne 0 ]; then
    exit "${statuses[0]}"
fi
exit "${statuses[1]}"
