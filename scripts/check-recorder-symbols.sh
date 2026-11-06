#!/bin/bash
# Recorder symbol gate (brief T16 A5): the terminal recorder (-DKITE_TERMINAL_RECORDER) must be absent from the normal
# app and present in the recorder build, so the absent check can never pass because of a wrong pattern.
# Scans every Mach-O file under <app>/Contents/MacOS (including Kite.debug.dylib) and <app>/Contents/Frameworks with
#   - `nm -a`, demangled (Swift mangling abbreviates repeated words, so raw symbol names may not contain the type
#     name literally), and
#   - `strings -a` (type-name metadata and string literals),
# for the type prefix TerminalRecorder and the environment variable name KITE_TERMREC_DIR.
# Usage: scripts/check-recorder-symbols.sh <path/to/App.app> absent|present
# Prints file names and hit counts only. Exit status: 0 pass, 1 fail, 2 usage error.

set -u

readonly PATTERN='TerminalRecorder|KITE_TERMREC_DIR'

if [ $# -ne 2 ] || { [ "$2" != absent ] && [ "$2" != present ]; }; then
    echo "usage: $0 <app> absent|present" >&2
    exit 2
fi
app=$1
mode=$2
if [ ! -d "$app/Contents/MacOS" ]; then
    echo "check-recorder-symbols: not an app bundle: $app" >&2
    exit 2
fi
demangle=$(xcrun --find swift-demangle 2>/dev/null) || {
    echo "check-recorder-symbols: swift-demangle not found (xcrun --find swift-demangle)" >&2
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
        echo "check-recorder-symbols: ${file#"$app"/}: $symbol_hits symbol and $string_hits string hits"
    fi
done < <(find "$app/Contents/MacOS" "$app/Contents/Frameworks" -type f -print0 2>/dev/null)

if [ "$scanned" -eq 0 ]; then
    echo "check-recorder-symbols: no Mach-O file found in $app" >&2
    exit 1
fi
if [ "$mode" = absent ] && [ "$total" -gt 0 ]; then
    echo "check-recorder-symbols: the terminal recorder must not be in this build ($total hits in $scanned files)" >&2
    exit 1
fi
if [ "$mode" = present ] && [ "$total" -eq 0 ]; then
    echo "check-recorder-symbols: no recorder symbol found in the recorder build ($scanned files scanned)" >&2
    exit 1
fi
echo "check-recorder-symbols: recorder $mode as required ($total hits in $scanned Mach-O files)"
exit 0
