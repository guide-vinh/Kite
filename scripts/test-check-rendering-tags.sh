#!/bin/bash
# Self-test of scripts/check-rendering-tags.sh (`make test-ci-scripts`, part of `make test`): the guard passes on the
# repository and fails on fake trees that break it (an untagged capture, a tag without its condition, a stale
# exemption); a tagged suite, a tagged test and an exempt file pass; a helper file without tests is not scanned.
# scripts/run-rendering-tests.sh exits 2 on bad usage.
# Runs shellcheck on the scripts when it is installed.
# Exit status: 0 if every case passes, 1 otherwise.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
check="$script_dir/check-rendering-tags.sh"
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-check-rendering-tags: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
failures=0

pass() { echo "PASS $1"; }
fail() {
    echo "FAIL $1${2:+ ($2)}"
    failures=$((failures + 1))
}

if "$check" "$script_dir/.." > /dev/null; then pass "the guard passes on the repository"; else fail "repository"; fi

fake="$work/fake"
rendering_case() { # <name> <expected status> <swift source> <exempt line>
    rm -rf "${fake:?}"
    mkdir -p "$fake/scripts" "$fake/AppTests"
    printf '%s\n' "$3" > "$fake/AppTests/ATests.swift"
    printf '# reviewed\n%s\n' "$4" > "$fake/scripts/rendering-exempt.txt"
    "$check" "$fake" > /dev/null 2>&1
    local status=$?
    if [ "$status" -eq "$2" ]; then pass "$1"; else fail "$1" "exit $status, expected $2"; fi
}
capture='let pixels = PixelProbe.pixels(in: window)'
rendering_case "a tagged suite passes" 0 "@Suite(.tags(.rendering), .runsRendering)
struct ATests { @Test func a() { $capture } }" ""
rendering_case "a tagged test passes" 0 "@Test(.tags(.rendering), .runsRendering) func a() { $capture }" ""
rendering_case "an untagged capture fails" 1 "@Test func a() { $capture }" ""
rendering_case "an untagged cacheDisplay fails" 1 "@Test func a() { view.cacheDisplay(in: r, to: rep) }" ""
rendering_case "an exempt file passes" 0 "@Test func a() { $capture }" "AppTests/ATests.swift synthetic input"
rendering_case "a tag without its condition fails" 1 "@Test(.tags(.rendering)) func a() { $capture }" ""
rendering_case "a stale exemption fails" 1 "@Test func a() {}" "AppTests/ATests.swift synthetic input"
rendering_case "a helper file without tests is not scanned" 0 "enum Probe { static let p = PixelProbe.self }" ""
rendering_case "a test without a pixel helper needs no tag" 0 "@Test func a() { #expect(1 + 1 == 2) }" ""

runner="$script_dir/run-rendering-tests.sh"
"$runner" > /dev/null 2>&1
status=$?
if [ "$status" -eq 2 ]; then pass "the runner without a log exits 2"; else fail "runner usage" "exit $status"; fi

if command -v shellcheck > /dev/null 2>&1; then
    if shellcheck "$check" "$runner" "${BASH_SOURCE[0]}"; then pass "shellcheck"; else fail "shellcheck"; fi
else
    echo "SKIP shellcheck (not installed)"
fi

if [ "$failures" -eq 0 ]; then
    echo "test-check-rendering-tags: all cases passed"
    exit 0
fi
echo "test-check-rendering-tags: $failures failure(s)"
exit 1
