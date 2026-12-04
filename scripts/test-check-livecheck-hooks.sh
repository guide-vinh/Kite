#!/bin/bash
# Tests scripts/check-livecheck-hooks.sh (LIVEFREE) on two fake apps in a temporary folder: one whose executable is a
# copy of /bin/sleep (no hook: absent passes, present fails) and one whose executable is a tiny Swift program holding
# the hook's launch argument (absent fails, present passes). Usage errors exit 2.
set -u
script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
gate="$script_dir/check-livecheck-hooks.sh"
temp=$(mktemp -d "${TMPDIR:-/tmp}/livecheck-hooks.XXXXXX")
trap 'rm -rf "$temp"' EXIT
failures=0
check() {
    local name=$1 expected=$2
    shift 2
    "$@" > /dev/null 2>&1
    local status=$?
    if [ "$status" -eq "$expected" ]; then
        echo "ok: $name"
    else
        echo "FAIL: $name (exit $status, expected $expected)"
        failures=$((failures + 1))
    fi
}
mkdir -p "$temp/Clean.app/Contents/MacOS" "$temp/Hooked.app/Contents/MacOS" "$temp/Placed.app/Contents/MacOS"
cp /bin/sleep "$temp/Clean.app/Contents/MacOS/Clean"
printf 'print(CommandLine.arguments.contains("-KiteLiveCheckHook"))\n' > "$temp/main.swift"
xcrun swiftc -o "$temp/Hooked.app/Contents/MacOS/Hooked" "$temp/main.swift" > /dev/null 2>&1 || {
    echo "FAIL: could not compile the hooked fake"
    exit 1
}
check "a build without the hook passes absent" 0 "$gate" "$temp/Clean.app" absent
check "a build without the hook fails present" 1 "$gate" "$temp/Clean.app" present
check "a build with the hook fails absent" 1 "$gate" "$temp/Hooked.app" absent
check "a build with the hook passes present" 0 "$gate" "$temp/Hooked.app" present
# SECONDSCREEN: the window placer's launch argument alone is caught too.
printf 'print(CommandLine.arguments.contains("-KiteLiveCheckScreen"))\n' > "$temp/placed.swift"
xcrun swiftc -o "$temp/Placed.app/Contents/MacOS/Placed" "$temp/placed.swift" > /dev/null 2>&1 || {
    echo "FAIL: could not compile the placer fake"
    exit 1
}
check "a build with the window placer fails absent" 1 "$gate" "$temp/Placed.app" absent
check "a build with the window placer passes present" 0 "$gate" "$temp/Placed.app" present
check "a bad mode is a usage error" 2 "$gate" "$temp/Clean.app" maybe
check "a folder that is no app is a usage error" 2 "$gate" "$temp" absent
[ "$failures" -eq 0 ] || exit 1
echo "test-check-livecheck-hooks: all passed"
