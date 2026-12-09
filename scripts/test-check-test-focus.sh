#!/bin/bash
# Self-test of scripts/check-test-focus.sh summary (brief TESTFOCUS2): which front apps count as a test host. Fixture
# samples only; starts no app and reads no front app.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=$(cd "$script_dir/.." && pwd -P)
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-check-test-focus: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
derived=$(dirname "$("$script_dir/derived-data-path.sh" "$root")")
failures=0

# expect <name> <wanted hits> <exe path>: one sample with that executable in front.
expect() {
    local hits
    printf '1\tcom.kite.app\t1\t%s\t-\n' "$3" > "$work/samples.tsv"
    hits=$("$script_dir/check-test-focus.sh" summary "$work/samples.tsv" "$root" \
        | sed -nE '1s/.*samples, ([0-9]+) with a test host.*/\1/p')
    if [ "$hits" = "$2" ]; then echo "PASS $1"; else echo "FAIL $1 (hits ${hits:-none}, wanted $2)"; failures=$((failures + 1)); fi
}

expect "this checkout's DerivedData test host counts" 1 "$derived/Kite-0/Build/Products/Debug/Kite.app/Contents/MacOS/Kite"
expect "another worktree's DerivedData test host counts" 1 "$derived/other-1/Build/Products/Debug/Kite.app/Contents/MacOS/Kite"
expect "an xcodebuild product elsewhere counts" 1 "/private/var/dd/Build/Products/Debug/Kite.app/Contents/MacOS/Kite"
expect "a package test helper counts" 1 "/Applications/Xcode.app/Contents/Developer/usr/bin/xctest"
expect "the person's installed Kite does not count" 0 "/Applications/Kite.app/Contents/MacOS/Kite"
expect "another app does not count" 0 "/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder"

if command -v shellcheck > /dev/null; then
    if shellcheck "$script_dir/check-test-focus.sh" "$0"; then echo "PASS shellcheck"; else echo "FAIL shellcheck"; failures=$((failures + 1)); fi
fi
[ "$failures" -eq 0 ] || { echo "test-check-test-focus: $failures case(s) failed"; exit 1; }
echo "test-check-test-focus: all cases passed"
