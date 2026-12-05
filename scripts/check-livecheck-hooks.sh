#!/bin/bash
# Live-check hook gate (LIVEFREE): the copy's command channel (App/Services/LiveCheck, `#if DEBUG` only) must be
# absent from every Release build and present in the Debug build, so the absent check can never pass because of a
# wrong pattern. Scans every Mach-O file under <app>/Contents/MacOS (including Kite.debug.dylib) and
# <app>/Contents/Frameworks with `nm -a`, demangled, and `strings -a`, for the type prefix LiveCheckHook, the launch
# argument -KiteLiveCheckHook and the notification suffix liveCheck.command, and (SECONDSCREEN) the window placer's
# types LiveCheckScreenPolicy and LiveCheckWindowPlacer and its launch argument -KiteLiveCheckScreen, and
# (TESTHOSTSCREEN) the test host's TestHostScreenPolicy.
# Usage: scripts/check-livecheck-hooks.sh <path/to/App.app> absent|present
# Prints file names and hit counts only. Exit status: 0 pass, 1 fail, 2 usage error.

set -u

readonly PATTERN='LiveCheckHook|liveCheck\.command|LiveCheckScreen|LiveCheckWindowPlacer|TestHostScreen'

if [ $# -ne 2 ] || { [ "$2" != absent ] && [ "$2" != present ]; }; then
    echo "usage: $0 <app> absent|present" >&2
    exit 2
fi
app=$1
mode=$2
if [ ! -d "$app/Contents/MacOS" ]; then
    echo "check-livecheck-hooks: not an app bundle: $app" >&2
    exit 2
fi
demangle=$(xcrun --find swift-demangle 2>/dev/null) || {
    echo "check-livecheck-hooks: swift-demangle not found (xcrun --find swift-demangle)" >&2
    exit 2
}

scanned=0
total=0
while IFS= read -r -d '' file; do
    file -b "$file" | grep -q 'Mach-O' || continue
    scanned=$((scanned + 1))
    symbol_hits=$(nm -a "$file" 2>/dev/null | "$demangle" | grep -cE "$PATTERN")
    string_hits=$(strings -a "$file" | grep -cE "$PATTERN")
    hits=$((symbol_hits + string_hits))
    total=$((total + hits))
    if [ "$hits" -gt 0 ]; then
        echo "check-livecheck-hooks: ${file#"$app"/}: $symbol_hits symbol and $string_hits string hits"
    fi
done < <(find "$app/Contents/MacOS" "$app/Contents/Frameworks" -type f -print0 2>/dev/null)

if [ "$scanned" -eq 0 ]; then
    echo "check-livecheck-hooks: no Mach-O file found in $app" >&2
    exit 1
fi
if [ "$mode" = absent ] && [ "$total" -gt 0 ]; then
    echo "check-livecheck-hooks: the live-check hook must not be in this build ($total hits in $scanned files)" >&2
    exit 1
fi
if [ "$mode" = present ] && [ "$total" -eq 0 ]; then
    echo "check-livecheck-hooks: no live-check hook found in the Debug build ($scanned files scanned)" >&2
    exit 1
fi
echo "check-livecheck-hooks: live-check hook $mode as required ($total hits in $scanned Mach-O files)"
exit 0
