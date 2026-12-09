#!/bin/bash
# Self-test of the hosted gate job's result (`make test-ci-scripts`, part of `make test`; ADR
# 2026-12-10-gate-job-green-when-it-ran): scripts/gate-verdict.sh on fixture summaries and blocking logs (passed, a test
# failed, a report step failed, the build failed, no summary), and that gate.yml hands its result on unchanged.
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
expect "the build failed: red, no test ran, the compiler error listed" buildfail 2 2 \
    "red: the blocking step stopped at build" "App/Foo.swift:3:1: error: cannot find Bar in scope"

fixture generatefail 2 "make: *** [generate] Error 1"
expect "make generate failed: red" generatefail 2 2 "red: the blocking step stopped at generate"

fixture unknown 137 "failed; 0 timing-budget tests skipped"
expect "the blocking step died without a make line: red" unknown 137 137 "red: the blocking step stopped at an unknown"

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
expect "no summary: red with the gate's exit" nosummary 1 1 "red: no summary"
expect "no summary although the gate exited 0: red" nosummary 0 1 "red: no summary"

status=0
"$verdict" x "$work/passed/summary.txt" "$work/passed/blocking.log" "$work/passed/out" > /dev/null 2>&1 || status=$?
if [ "$status" -eq 64 ]; then pass "a wrong argument exits 64"; else fail "a wrong argument exits 64" "exit $status"; fi

# The workflow: the gate step ends with gate-verdict.sh's status, nothing swallows it, summary and upload always run and
# the upload carries failures.txt.
# shellcheck disable=SC2016 # the workflow's own text
if grep -qF 'scripts/gate-verdict.sh "$gate_status" build/gate-summary.txt build/logs/gate/blocking.log build/gate-result' \
    "$workflow" && ! grep -q 'continue-on-error' "$workflow"; then
    pass "the gate step ends with the verdict's status"
else
    fail "the gate step ends with the verdict's status" "changed"
fi
# shellcheck disable=SC2016 # the workflow's own text
if grep -qF '|| gate_status=$?' "$workflow"; then
    pass "the gate's own exit reaches the verdict"
else
    fail "the gate's own exit reaches the verdict" "changed"
fi
for step in Summary "Upload gate log"; do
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
