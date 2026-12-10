#!/bin/bash
# Self-test of the hosted gate job's result (`make test-ci-scripts`, part of `make test`; ADR
# 2026-12-10-gate-job-green-when-it-ran, 2026-12-10-gate-job-green-when-the-workflow-started): scripts/gate-verdict.sh on
# fixture summaries and blocking logs (passed, a test failed, a report step failed, the build failed, no summary) and
# with --not-run, and that gate.yml ends green with a `not run: <step>: <reason>` verdict when a step could not run.
# Exit status: 0 if every case passes, 1 otherwise.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
verdict="$script_dir/gate-verdict.sh"
workflow="$script_dir/../.github/workflows/gate.yml"
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-gate-verdict: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1 ($2)"; failures=$((failures + 1)); }

# fixture <name> <blocking exit> <blocking reason> [<report exit>]: a summary as gate.sh writes it.
fixture() {
    mkdir -p "$work/$1"
    {
        printf 'GATE | %-8s | %-19s | exit %-3s | %s\n' BLOCKING "generate build test" "$2" "$3"
        printf 'GATE | %-8s | %-19s | exit %-3s | %s\n' REPORT timing-budget "${4:-0}" "31 of 31 passed"
        printf 'GATE | %-8s | %-19s | exit %-3s | %s\n' REPORT rendering - "skipped (opt-in)"
        printf 'GATE | %-8s | %-19s | exit %-3s | %s\n' REPORT lint 0 passed
    } > "$work/$1/summary.txt"
    : > "$work/$1/blocking.log"
}

# expect <name> <fixture> <gate exit> <wanted exit> <wanted verdict start> [<failures.txt must hold>...]
expect() {
    local name=$1 folder="$work/$2" status=0 output wanted
    output=$("$verdict" "$3" "$folder/summary.txt" "$folder/blocking.log" "$folder/out") || status=$?
    if [ "$status" -ne "$4" ]; then
        fail "$name" "exit $status, wanted $4: $output"
        return
    fi
    if ! grep -q "^verdict: $5" "$folder/out/verdict.txt"; then
        fail "$name" "no \"verdict: $5\" in: $(tail -1 "$folder/out/verdict.txt")"
        return
    fi
    shift 5
    for wanted in "$@"; do
        grep -qF -- "$wanted" "$folder/out/failures.txt" || { fail "$name" "failures.txt lacks \"$wanted\""; return; }
    done
    pass "$name"
}

fixture passed 0 "passed; 31 timing-budget tests skipped"
expect "every step passed: green, failures.txt empty" passed 0 0 "green: the gate ran; nothing failed"
if [ ! -s "$work/passed/out/failures.txt" ]; then
    pass "failures.txt is empty when nothing failed"
else
    fail "failures.txt is empty when nothing failed" "$(cat "$work/passed/out/failures.txt")"
fi

fixture testfail 2 "make: *** [test] Error 65; 31 timing-budget tests skipped"
cat > "$work/testfail/blocking.log" << 'EOF'
==> swift test GitKit
✔ Test parsesBranch() passed after 0.001 seconds.
✘ Test parsesRenamedFile() failed after 0.002 seconds with 1 issue.
✘ Test parsesRenamedFile() failed after 0.002 seconds with 1 issue.
Test Case '-[KiteTests.TreeTests testExpands]' failed (0.010 seconds).
make: *** [test] Error 65
EOF
expect "a failed test: green, the test named" testfail 2 0 "green: the gate ran; 3 failure" \
    "GATE | BLOCKING | generate build test | exit 2" "TEST parsesRenamedFile() failed" \
    "TEST KiteTests.TreeTests testExpands failed"

fixture scriptfail 2 "make: *** [test-dist-scripts] Error 1; 0 timing-budget tests skipped"
printf 'PASS dist builds\nFAIL dist signs the app (exit 1)\nmake: *** [test-dist-scripts] Error 1\n' \
    > "$work/scriptfail/blocking.log"
expect "a failed script self-test: green, its FAIL line kept" scriptfail 2 0 "green: the gate ran" \
    "CHECK FAIL dist signs the app (exit 1)"

fixture reportfail 0 "passed" 1
expect "a failed report step: green, the step listed" reportfail 0 0 "green: the gate ran; 1 failure" \
    "GATE | REPORT   | timing-budget       | exit 1"

fixture buildfail 2 "make: *** [build] Error 65; 0 timing-budget tests skipped"
printf 'App/Foo.swift:3:1: error: cannot find Bar in scope\nmake: *** [build] Error 65\n' > "$work/buildfail/blocking.log"
expect "the build failed: not run, exit 0, the compiler error listed" buildfail 2 0 \
    "not run: build: the blocking step stopped before any test ran (gate exit 2)" \
    "not run: build:" "App/Foo.swift:3:1: error: cannot find Bar in scope"
if head -1 "$work/buildfail/out/failures.txt" | grep -q '^not run: build: '; then
    pass "the not-run line is the first line of failures.txt"
else
    fail "the not-run line is the first line of failures.txt" "$(head -1 "$work/buildfail/out/failures.txt")"
fi

fixture generatefail 2 "make: *** [generate] Error 1"
expect "make generate failed: not run" generatefail 2 0 "not run: generate: " "not run: generate: "

fixture resolvefail 2 "make: *** [resolve-pins] Error 74"
printf 'xcodebuild: error: Could not resolve package dependencies:\nmake: *** [resolve-pins] Error 74\n' \
    > "$work/resolvefail/blocking.log"
expect "the package resolve failed: not run, the error listed" resolvefail 2 0 "not run: resolve-pins: " \
    "xcodebuild: error: Could not resolve package dependencies:"

fixture unknown 137 "failed; 0 timing-budget tests skipped"
expect "the blocking step died without a make line: not run" unknown 137 0 "not run: gate: the blocking step stopped"

# A hosted-only test failed after the blocking step passed (ADR 2026-12-09-tests-never-take-the-front): the gate exits 1,
# tests ran, so green, the hosted-only line and the failed test named from the extra log.
fixture hostedfail 0 "passed; 31 timing-budget tests skipped"
printf 'GATE | %-8s | %-19s | exit %-3s | %s\n' BLOCKING hosted-only 1 "2 tests, 2 ran, 1 failed or missing" \
    >> "$work/hostedfail/summary.txt"
printf "Test Case '-[KiteTests.FocusTests testKeyWindow]' failed (0.010 seconds).\n" > "$work/hostedfail/hosted.log"
status=0
"$verdict" 1 "$work/hostedfail/summary.txt" "$work/hostedfail/blocking.log" "$work/hostedfail/out" \
    "$work/hostedfail/hosted.log" > /dev/null || status=$?
if [ "$status" -eq 0 ] && grep -q '^verdict: green: the gate ran; 2 failure' "$work/hostedfail/out/verdict.txt" \
    && grep -qF 'GATE | BLOCKING | hosted-only' "$work/hostedfail/out/failures.txt" \
    && grep -qF 'TEST KiteTests.FocusTests testKeyWindow failed' "$work/hostedfail/out/failures.txt"; then
    pass "a failed hosted-only test: green, the test named"
else
    fail "a failed hosted-only test: green, the test named" "exit $status: $(tail -1 "$work/hostedfail/out/verdict.txt")"
fi

mkdir -p "$work/nosummary"
expect "no summary: not run, with the gate's exit" nosummary 1 0 "not run: gate: no summary (the gate stopped before it, gate exit 1)"
expect "no summary although the gate exited 0: not run" nosummary 0 0 "not run: gate: no summary"

# --not-run: a step before the gate could not run.
status=0
output=$("$verdict" --not-run "resolve: the package dependencies did not resolve in 3 attempts" "$work/notrun") || status=$?
if [ "$status" -eq 0 ] && [ "$(cat "$work/notrun/failures.txt")" = \
    "not run: resolve: the package dependencies did not resolve in 3 attempts" ] \
    && grep -qx 'verdict: not run: resolve: the package dependencies did not resolve in 3 attempts' "$work/notrun/verdict.txt"; then
    pass "--not-run writes the step and reason to failures.txt and verdict.txt"
else
    fail "--not-run writes the step and reason to failures.txt and verdict.txt" "exit $status: $output"
fi
for args in "--not-run" "--not-run x" "--not-run '' $work/x"; do
    status=0
    eval "\"\$verdict\" $args" > /dev/null 2>&1 || status=$?
    if [ "$status" -eq 64 ]; then pass "wrong --not-run arguments exit 64: $args"; else fail "wrong --not-run arguments exit 64: $args" "exit $status"; fi
done

status=0
"$verdict" x "$work/passed/summary.txt" "$work/passed/blocking.log" "$work/passed/out" > /dev/null 2>&1 || status=$?
if [ "$status" -eq 64 ]; then pass "a wrong argument exits 64"; else fail "a wrong argument exits 64" "exit $status"; fi

# The workflow (ADR 2026-12-10-gate-job-green-when-the-workflow-started): the gate's own exit reaches the verdict; a step
# that cannot run records KITE_NOT_RUN and ends green; checkout and the package resolve are retried; the Verdict step
# writes the not-run line; nothing in the job ends red on purpose.
# shellcheck disable=SC2016 # the workflow's own text
for text in 'scripts/gate-verdict.sh "$gate_status" build/gate-summary.txt build/logs/gate/blocking.log build/gate-result' \
    '|| gate_status=$?' 'not_run() { echo "KITE_NOT_RUN=$1: ' "id: checkout3" "if: steps.checkout2.outcome == 'failure'" \
    'scripts/ci-retry.sh "$RETRY_ATTEMPTS" "$RETRY_PAUSE_SECONDS" "$log" -- make resolve-pins' \
    "if: env.KITE_NOT_RUN == '' && steps.resolve.outcome == 'success'" \
    'scripts/gate-verdict.sh --not-run "$reason" "$out"' 'echo "KITE_NOT_RUN=checkout: '; do
    if grep -qF -- "$text" "$workflow"; then pass "gate.yml: $text"; else fail "gate.yml: $text" "missing"; fi
done
# shellcheck disable=SC2016 # the workflow's own text
if ! grep -qE '(^|[^_])exit [1-9]|::error::' "$workflow"; then
    pass "gate.yml: no step exits red or writes an error on purpose"
else
    fail "gate.yml: no step exits red or writes an error on purpose" "$(grep -nE '(^|[^_])exit [1-9]|::error::' "$workflow" | head -3)"
fi
traps=$(grep -c "trap 'status=\$?; \[ \"\$status\" -eq 0 \] || not_run " "$workflow")
helpers=$(grep -c 'not_run() {' "$workflow")
if [ "$traps" -ge 5 ] && [ "$helpers" -ge "$traps" ]; then
    pass "gate.yml: every setup step turns an unexpected failure into a not-run record ($traps traps)"
else
    fail "gate.yml: every setup step turns an unexpected failure into a not-run record" "$traps traps, $helpers helpers"
fi
for step in Verdict Summary "Upload gate log"; do
    if grep -A1 -x "      - name: $step" "$workflow" | grep -qx '        if: always()'; then
        pass "$step runs on red too"
    else
        fail "$step runs on red too" "no if: always()"
    fi
done
if grep -qx '            build/gate-result/' "$workflow"; then
    pass "the artifact carries failures.txt"
else
    fail "the artifact carries failures.txt" "no build/gate-result/ path"
fi

if command -v shellcheck > /dev/null 2>&1; then
    if shellcheck "$verdict" "$script_dir/test-gate-verdict.sh"; then pass shellcheck; else fail shellcheck "findings"; fi
fi
[ "$failures" -eq 0 ] || { echo "test-gate-verdict: $failures case(s) failed"; exit 1; }
echo "test-gate-verdict: all cases passed"
