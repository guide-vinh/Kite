#!/bin/bash
# Self-test of scripts/ci-retry.sh (`make test-ci-scripts`, part of `make test`; ADR
# 2026-12-10-gate-job-green-when-the-workflow-started): a command that passes at once, one that passes on its second
# attempt, one that never passes (the last exit, every attempt logged), and wrong arguments. No network, no pause.
# Exit status: 0 if every case passes, 1 otherwise.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
retry="$script_dir/ci-retry.sh"
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-ci-retry: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1 ($2)"; failures=$((failures + 1)); }

# flaky <counter file> <failures before a pass> <exit>: fails until it has run <failures> times.
cat > "$work/flaky" << 'STUB'
#!/bin/bash
count=$(($(cat "$1" 2> /dev/null || echo 0) + 1))
echo "$count" > "$1"
echo "flaky run $count"
[ "$count" -gt "$2" ] && exit 0
echo "error: no network" >&2
exit "$3"
STUB
chmod +x "$work/flaky"

# expect <name> <attempts> <failures before a pass> <wanted exit> <wanted runs>
expect() {
    local name=$1 counter="$work/$1.count" log="$work/$1.log" status=0 output runs
    output=$("$retry" "$2" 0 "$log" -- "$work/flaky" "$counter" "$3" 7) || status=$?
    runs=$(cat "$counter" 2> /dev/null || echo 0)
    if [ "$status" -ne "$4" ] || [ "$runs" -ne "$5" ]; then
        fail "$name" "exit $status runs $runs, wanted exit $4 runs $5: $output"
    elif [ "$(grep -c '^==== attempt ' "$log")" -ne "$5" ] || ! grep -qF "flaky run $5" "$log"; then
        fail "$name" "the log does not hold every attempt: $(tr '\n' '|' < "$log")"
    else
        pass "$name"
    fi
}

expect "passes at once: one run" 3 0 0 1
expect "passes on the second attempt: two runs" 3 1 0 2
expect "never passes: three runs, the last exit" 3 9 7 3
shown=$("$retry" 2 0 "$work/out.log" -- "$work/flaky" "$work/out.count" 9 7)
if grep -qF 'error: no network' <<< "$shown"; then
    pass "a failed attempt shows the log's last lines"
else
    fail "a failed attempt shows the log's last lines" "not shown"
fi
for args in "0 0 $work/x.log -- true" "3 x $work/x.log -- true" "3 0 $work/x.log true" "3 0 $work/x.log --"; do
    status=0
    # shellcheck disable=SC2086 # the cases are word lists
    "$retry" $args > /dev/null 2>&1 || status=$?
    if [ "$status" -eq 64 ]; then pass "wrong arguments exit 64: $args"; else fail "wrong arguments exit 64: $args" "exit $status"; fi
done

if command -v shellcheck > /dev/null 2>&1; then
    if shellcheck "$retry" "$script_dir/test-ci-retry.sh"; then pass shellcheck; else fail shellcheck "findings"; fi
fi
[ "$failures" -eq 0 ] || { echo "test-ci-retry: $failures case(s) failed"; exit 1; }
echo "test-ci-retry: all cases passed"
