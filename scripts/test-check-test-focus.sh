#!/bin/bash
# Self-test of scripts/check-test-focus.sh summary (brief TESTFOCUS2): which front apps count as a test host. Fixture
# samples only; starts no app and reads no front app.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=$(cd "$script_dir/.." && pwd -P)
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-check-test-focus: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
derived=$("$script_dir/derived-data-path.sh" "$root")
failures=0

# expect <name> <wanted hits> <exe path> [<bundle id>]: one sample with that executable in front.
expect() {
    local hits
    printf '1\t%s\t1\t%s\t-\n' "${4:-com.kite.app}" "$3" > "$work/samples.tsv"
    hits=$("$script_dir/check-test-focus.sh" summary "$work/samples.tsv" "$root" \
        | sed -nE '1s/.*samples, ([0-9]+) with Kite.s test host.*/\1/p')
    if [ "$hits" = "$2" ]; then echo "PASS $1"; else echo "FAIL $1 (hits ${hits:-none}, wanted $2)"; failures=$((failures + 1)); fi
}

expect "this gate's DerivedData test host counts" 1 "$derived/Build/Products/Debug/Kite.app/Contents/MacOS/Kite"
expect "a package test binary of this checkout counts" 1 "$root/Packages/CoreKit/.build/debug/CoreKitPackageTests"
expect "a package test helper running this checkout's bundle counts" 1 \
    "/Applications/Xcode.app/Contents/Developer/usr/bin/xctest -- xctest $root/Packages/CoreKit/.build/debug/CoreKitPackageTests.xctest"
expect "another worktree's DerivedData Kite does not count" 0 "$(dirname "$derived")/other-1/Build/Products/Debug/Kite.app/Contents/MacOS/Kite"
expect "another project's xcodebuild product does not count" 0 \
    "/private/var/wt/build/macos/Build/Products/Debug/Probe.app/Contents/MacOS/Probe" com.example.probe
expect "another project's package test helper does not count" 0 \
    "/Applications/Xcode.app/Contents/Developer/usr/bin/xctest -- xctest /private/var/other/.build/debug/OtherPackageTests.xctest"
expect "the person's installed Kite does not count" 0 "/Applications/Kite.app/Contents/MacOS/Kite"
expect "another app does not count" 0 "/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder" com.apple.finder

# Other apps are named with their counts, Kite's test host is not among them.
printf '1\tcom.example.probe\t1\t/x/Build/Products/Debug/Probe.app/Contents/MacOS/Probe\t-\n2\tcom.kite.app\t2\t%s\t-\n' \
    "$derived/Build/Products/Debug/Kite.app/Contents/MacOS/Kite" > "$work/samples.tsv"
line=$("$script_dir/check-test-focus.sh" summary "$work/samples.tsv" "$root" | head -1)
case "$line" in
    *"2 samples, 1 with Kite's test host in front"*"other apps in front: com.example.probe=1") echo "PASS other apps are named" ;;
    *) echo "FAIL other apps are named ($line)"; failures=$((failures + 1)) ;;
esac

if command -v shellcheck > /dev/null; then
    if shellcheck "$script_dir/check-test-focus.sh" "$0"; then echo "PASS shellcheck"; else echo "FAIL shellcheck"; failures=$((failures + 1)); fi
fi
[ "$failures" -eq 0 ] || { echo "test-check-test-focus: $failures case(s) failed"; exit 1; }
echo "test-check-test-focus: all cases passed"
