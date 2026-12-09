#!/bin/bash
# The hosted gate job's colour and its failures file (ADR 2026-12-10-gate-job-green-when-it-ran), for the gate step of
# .github/workflows/gate.yml, after scripts/gate.sh:
#   scripts/gate-verdict.sh <gate exit> <summary file> <blocking log> <out dir>
# Writes <out dir>/failures.txt: every BLOCKING or REPORT line of the summary that did not pass, then the failed tests and
# checks the blocking log names (Swift Testing, XCTest, the scripts' FAIL lines; compiler errors when the build failed),
# empty when nothing failed; and <out dir>/verdict.txt: the summary, the failures and one `verdict:` line.
# The colour says whether the gate ran, the files say whether Kite passed (PO 2026-12-09: a run that ran is green; failed
# tests go to the artifact). Exit: 0 the gate ran to its summary, also when tests or report steps failed; otherwise the
# gate's exit (1 when that was 0): no summary (the gate stopped before it), or the blocking step stopped in a setup
# target (hooks, generate, resolve-pins, build), so no test ran; 64 wrong arguments.
# scripts/gate-local.sh and scripts/pre-push-gate.sh keep reading gate.sh's own exit, which this does not change.
set -uo pipefail

readonly failure_limit=200 # lines of failures.txt; the logs in the artifact hold the rest
readonly setup_targets='hooks|generate|resolve-pins|build'

[ "$#" -eq 4 ] && [[ $1 =~ ^[0-9]+$ ]] || {
    echo "usage: scripts/gate-verdict.sh <gate exit> <summary file> <blocking log> <out dir>" >&2
    exit 64
}
gate_exit=$1 summary=$2 log=$3 out=$4
mkdir -p "$out" || exit 64
failures="$out/failures.txt"
: > "$failures"

# The summary lines that did not pass: exit not 0 and not "-" (skipped).
if [ -f "$summary" ]; then
    awk -F' [|] ' '/^GATE [|]/ { exit_field = $4; sub(/^exit +/, "", exit_field); sub(/ +$/, "", exit_field)
        if (exit_field != "0" && exit_field != "-") print }' "$summary" >> "$failures"
fi
blocking=$(grep -E '^GATE [|] BLOCKING ' "$summary" 2> /dev/null | tail -1)
stage=$(sed -nE 's/.*make: \*\*\* \[([^]]+)\].*/\1/p' <<< "$blocking")

if [ -f "$log" ]; then
    {
        sed -nE 's/.*✘ Test ([^ ]+\)) failed.*/TEST \1 failed/p' "$log"
        sed -nE "s/.*Test Case '-\\[([^]]+)\\]' failed.*/TEST \\1 failed/p" "$log"
        sed -nE 's/^FAIL (.*)/CHECK FAIL \1/p' "$log"
        if [[ $stage =~ ^($setup_targets)$ ]]; then grep -E '(^|: )error: ' "$log"; fi
    } | awk '!seen[$0]++' | head -n "$failure_limit" >> "$failures"
fi

if [ -z "$blocking" ]; then
    reason="red: no summary (the gate stopped before it, gate exit $gate_exit)"
elif [ "$gate_exit" -ne 0 ] && { [ -z "$stage" ] || [[ $stage =~ ^($setup_targets)$ ]]; }; then
    reason="red: the blocking step stopped at ${stage:-an unknown point} before any test ran (gate exit $gate_exit)"
elif [ -s "$failures" ]; then
    reason="green: the gate ran; $(grep -c . "$failures") failure line(s) in failures.txt"
else
    reason="green: the gate ran; nothing failed"
fi

{
    cat "$summary" 2> /dev/null
    echo "failures:"
    sed 's/^/  /' "$failures"
    echo "verdict: $reason"
} > "$out/verdict.txt"
cat "$out/verdict.txt"

case "$reason" in
    green:*) exit 0 ;;
    *) [ "$gate_exit" -ne 0 ] && exit "$gate_exit"; exit 1 ;;
esac
