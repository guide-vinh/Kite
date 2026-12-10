#!/bin/bash
# The hosted gate job's verdict and its failures file (ADR 2026-12-10-gate-job-green-when-it-ran, ADR
# 2026-12-10-gate-job-green-when-the-workflow-started), for .github/workflows/gate.yml:
#   scripts/gate-verdict.sh <gate exit> <summary file> <blocking log> <out dir> [<test log>...]    after scripts/gate.sh
#   scripts/gate-verdict.sh --not-run "<step>: <reason>" <out dir>               when a setup step could not run
# Writes <out dir>/failures.txt: a `not run: <step>: <reason>` line first when the gate could not run its tests, every
# BLOCKING or REPORT line of the summary that did not pass, then the failed tests and checks the blocking log names
# (Swift Testing, XCTest, the scripts' FAIL lines; compiler errors when a setup target failed) and the failed tests of
# each further <test log> (the hosted-only run's, ADR 2026-12-09-tests-never-take-the-front), empty when nothing
# failed; and <out dir>/verdict.txt: the summary, the failures and one `verdict:` line (`green: ...` or `not run: ...`).
# The job is green whenever the workflow could start (PO 2026-12-10: no red run); the files say what ran and what
# failed. A gate without a summary, or whose blocking step stopped in a setup target (hooks, generate, resolve-pins,
# build) so that no test ran, is `not run`, not red. Exit: 0 when the files were written, 64 wrong arguments.
# A gate exit that is not 0 while the blocking step passed comes from a later step that ran tests (hosted-only): green.
# scripts/gate-local.sh and scripts/pre-push-gate.sh keep reading gate.sh's own exit, which this does not change.
set -uo pipefail

readonly failure_limit=200 # lines of failures.txt; the logs in the artifact hold the rest
readonly setup_targets='hooks|generate|resolve-pins|build'

usage() {
    echo "usage: scripts/gate-verdict.sh <gate exit> <summary file> <blocking log> <out dir> [<test log>...]" >&2
    echo "       scripts/gate-verdict.sh --not-run \"<step>: <reason>\" <out dir>" >&2
    exit 64
}

# --not-run: a step before the gate could not run (checkout, Xcode, package resolve, ...); one line says which and why.
if [ "${1:-}" = --not-run ]; then
    [ "$#" -eq 3 ] && [ -n "$2" ] && [ -n "$3" ] || usage
    mkdir -p "$3" || exit 64
    printf 'not run: %s\n' "$2" > "$3/failures.txt"
    printf 'failures:\n  not run: %s\nverdict: not run: %s\n' "$2" "$2" > "$3/verdict.txt"
    cat "$3/verdict.txt"
    exit 0
fi
[ "$#" -ge 4 ] && [[ $1 =~ ^[0-9]+$ ]] || usage
gate_exit=$1 summary=$2 log=$3 out=$4
shift 4
test_logs=("$@")
mkdir -p "$out" || exit 64
failures="$out/failures.txt"
: > "$failures"

# The summary lines that did not pass: exit not 0 and not "-" (skipped).
if [ -f "$summary" ]; then
    awk -F' [|] ' '/^GATE [|]/ { exit_field = $4; sub(/^exit +/, "", exit_field); sub(/ +$/, "", exit_field)
        if (exit_field != "0" && exit_field != "-") print }' "$summary" >> "$failures"
fi
blocking=$(grep -E '^GATE [|] BLOCKING [|] generate build test ' "$summary" 2> /dev/null | tail -1)
stage=$(sed -nE 's/.*make: \*\*\* \[([^]]+)\].*/\1/p' <<< "$blocking")
blocking_exit=$(sed -nE 's/.*[|] exit ([0-9]+) .*/\1/p' <<< "$blocking")

# The failed tests of one log: Swift Testing and XCTest lines.
failed_tests() {
    sed -nE 's/.*✘ Test ([^ ]+\)) failed.*/TEST \1 failed/p' "$1"
    sed -nE "s/.*Test Case '-\\[([^]]+)\\]' failed.*/TEST \\1 failed/p" "$1"
}

if [ -f "$log" ]; then
    {
        failed_tests "$log"
        sed -nE 's/^FAIL (.*)/CHECK FAIL \1/p' "$log"
        if [[ $stage =~ ^($setup_targets)$ ]]; then grep -E '(^|: )error: ' "$log"; fi
    } | awk '!seen[$0]++' | head -n "$failure_limit" >> "$failures"
fi
for test_log in ${test_logs[@]+"${test_logs[@]}"}; do
    [ -f "$test_log" ] && failed_tests "$test_log" | awk '!seen[$0]++' | head -n "$failure_limit" >> "$failures"
done

not_run=""
if [ -z "$blocking" ]; then
    not_run="gate: no summary (the gate stopped before it, gate exit $gate_exit)"
elif [ "$gate_exit" -ne 0 ] && [ "$blocking_exit" != 0 ] && { [ -z "$stage" ] || [[ $stage =~ ^($setup_targets)$ ]]; }; then
    not_run="${stage:-gate}: the blocking step stopped before any test ran (gate exit $gate_exit)"
fi
if [ -n "$not_run" ]; then
    reason="not run: $not_run"
    { echo "$reason"; cat "$failures"; } > "$failures.new" && mv "$failures.new" "$failures"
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
exit 0
