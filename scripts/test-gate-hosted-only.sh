#!/bin/bash
# Self-test of scripts/gate.sh's hosted_only_tests and result_of (brief TESTFOCUS3): a parameterized `.hostedOnly` test
# is named with its argument labels, as Swift Testing and -only-testing name it, and its result is read from the log.
# Also run_timing (TIMINGLEAK): the timing-budget tests run one at a time. Fixture files and stubs only; runs no test
# and no xcodebuild.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-gate-hosted-only: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1 ($2)"; failures=$((failures + 1)); }

# The two functions, as gate.sh defines them.
eval "$(sed -n '/^hosted_only_tests() {/,/^}/p; /^result_of() {/,/^}/p' "$script_dir/gate.sh")"

mkdir -p "$work/AppTests/Support"
cat > "$work/AppTests/FooTests.swift" << 'SWIFT'
struct FooTests {
    @Test(.hostedOnly, arguments: [false, true])
    func moved(byDrop: Bool) async throws {}
    @Test(.hostedOnly) func plain() {}
    @Test(.hostedOnly, arguments: [1], [2])
    func two(first a: Int, _ b: Int) {}
    @Test func notHosted() {}
}
SWIFT
echo 'static var hostedOnly: Self { .enabled(if: true) } func ignored() {}' > "$work/AppTests/Support/HostedOnly.swift"

listed=$(cd "$work" && hosted_only_tests)
wanted=$'AppTests/FooTests.swift moved byDrop:\nAppTests/FooTests.swift plain -\nAppTests/FooTests.swift two first:_:'
if [ "$listed" = "$wanted" ]; then pass "hosted-only tests listed with their argument labels"; else fail "listed" "$listed"; fi

cat > "$work/hosted-only.log" << 'LOG'
✘ Test moved(byDrop:) recorded an issue with 1 argument byDrop → true at FooTests.swift:54:9: Expectation failed: x
✘ Test moved(byDrop:) with 2 test cases failed after 8.224 seconds with 1 issue.
✔ Test plain() passed after 0.120 seconds.
LOG
read -r verdict seconds issue <<< "$(result_of "$work/hosted-only.log" moved "byDrop:")"
if [ "$verdict $seconds" = "failed 8.224" ] && [ "$issue" = "FooTests.swift:54:9: Expectation failed: x" ]; then
    pass "a parameterized test's result and issue"
else
    fail "a parameterized test's result and issue" "$verdict $seconds $issue"
fi
# The runner's own line (gate 48445422957, hosted-only.log): a parameterized test that ran reports its test cases.
printf '\xe2\x80\x8b\xe2\x9c\x94 Test moved(byDrop:) with 2 test cases passed after 3.451 seconds.\n' > "$work/runner.log"
read -r verdict seconds _ <<< "$(result_of "$work/runner.log" moved "byDrop:")"
if [ "$verdict $seconds" = "passed 3.451" ]; then pass "the runner's parameterized line"; else fail "runner line" "$verdict $seconds"; fi
read -r verdict _ <<< "$(result_of "$work/hosted-only.log" plain)"
if [ "$verdict" = passed ]; then pass "a plain test's result"; else fail "a plain test's result" "$verdict"; fi
read -r verdict _ <<< "$(result_of "$work/hosted-only.log" two "first:_:")"
if [ "$verdict" = missing ]; then pass "a test without a result is missing"; else fail "missing" "$verdict"; fi

# TIMINGLEAK: the timing-budget tests run one at a time (run_timing), packages and app alike; stubs record how.
eval "$(sed -n '/^run_timing() {/,/^}/p' "$script_dir/gate.sh")"
swift() { echo "swift width=${SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH:-unset} $*" >> "$work/calls"; }
xcodebuild() { echo "xcodebuild width=${TEST_RUNNER_SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH:-unset}" >> "$work/calls"; }
(cd "$work" && mkdir -p scripts && printf '#!/bin/bash\necho dd\n' > scripts/derived-data-path.sh \
    && chmod +x scripts/derived-data-path.sh \
    && run_timing "$work/timing.log" <<< $'Packages/TerminalKit/Tests/T/FeedTests.swift feed\nAppTests/BarTests.swift bar')
if grep -q '^swift width=1 .*--no-parallel' "$work/calls" && grep -q '^xcodebuild width=1$' "$work/calls"; then
    pass "timing-budget tests run one at a time"
else
    fail "timing-budget tests run one at a time" "$(tr '\n' '|' < "$work/calls")"
fi

if command -v shellcheck > /dev/null 2>&1; then
    if shellcheck "$0"; then pass "shellcheck"; else fail "shellcheck" "see above"; fi
fi
[ "$failures" -eq 0 ] || { echo "test-gate-hosted-only: $failures case(s) failed"; exit 1; }
echo "test-gate-hosted-only: all cases passed"
