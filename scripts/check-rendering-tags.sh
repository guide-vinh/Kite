#!/bin/bash
# Guard for the rendering skip in the gate's blocking step (ADR 2026-12-03-rendering-tests-do-not-block-the-gate):
# scans the Swift test files that `make test` runs (Packages/*/Tests, AppTests; files with an `@Test`) so that a new
# test judged on rendered pixels can neither block the gate nor drop out of its report.
#   1. Every test file that uses a pixel helper (a capture: cacheDisplay, a bitmap rep, SnapshotRenderer.render or
#      .capture, PixelProbe, PixelDiff, CapturePixels, the contrast sampler, the layout audit, the terminal captures,
#      live terminal columns, a SwiftUI ImageRenderer image) carries `.tags(.rendering)` on its suite or on its
#      rendering tests, or is listed in scripts/rendering-exempt.txt (reviewed: uses the helper but its verdict reads
#      no rendered pixel).
#   2. Every `.tags(.rendering)` comes with `.runsRendering` (the shared KITE_SKIP_RENDERING_TESTS switch), and the
#      other way round.
#   3. Every exemption names an existing file that still uses a pixel helper and is not tagged.
#   scripts/check-rendering-tags.sh [<root>]   default root: the repository. Prints the tagged file and trait counts.
# Exit status: 0 when all hold, 1 otherwise.
set -uo pipefail

root=${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
exempt_list="$root/scripts/rendering-exempt.txt"
helpers='cacheDisplay\(|bitmapImageRepForCachingDisplay|colorAt\(x:|\.bitmapData|CGWindowListCreateImage|NSBitmapImageRep'
helpers+='|SnapshotRenderer\.(render|capture)\(|SnapshotAudit\.run|LayoutAudit\.(findings|expectNoFindings|audit)\('
helpers+='|\bPixelProbe\b|\bPixelDiff\b|\bCapturePixels\b|\bColorHistogram\b|\bTextContrastSampler\b'
helpers+='|\bCoveredTextProbe\b|TerminalViewCapture\.(captureAlone|overlay)|TerminalGridCapture\.(drawDirectly|overlay)'
helpers+='|\bSettingsCapture\b|\bProjectSwitcherRender\b|\bTerminalFailureMarkGeometry\b|\.inkGaps\(|\.rowRuns\('
helpers+='|renderSelectedRow|settledTerminalColumns|await [A-Za-z]+\.render\(|await (self\.)?(searchEverywhere|findInFiles)\('
helpers+='|\bAgentInk\b|ScrollerTestSupport\.(cacheDisplay|inkPixels|rgb)\(|ImageRenderer\(|\bRenderedPixels\b'
tag='.tags(.rendering)'
condition='.runsRendering'

[ -f "$exempt_list" ] || { echo "check-rendering-tags: missing $exempt_list" >&2; exit 1; }
cd "$root" || exit 1
failures=0
exempt=$(grep -vE '^(#|$)' "$exempt_list" | cut -d' ' -f1)
is_exempt() { grep -qxF -- "$1" <<< "$exempt"; }

files=$(find Packages/*/Tests AppTests -name '*.swift' -type f 2> /dev/null | LC_ALL=C sort)
tagged=0
tagged_files=0
while IFS= read -r file; do
    [ -n "$file" ] || continue
    case $file in */RenderingTest.swift) continue ;; esac # the traits' own declaration and its usage comment
    tags=$(grep -cF -- "$tag" "$file")
    conditions=$(grep -cE -- '\.runsRendering[,)]' "$file")
    tagged=$((tagged + tags))
    [ "$tags" -gt 0 ] && tagged_files=$((tagged_files + 1))
    if [ "$tags" -ne "$conditions" ]; then
        echo "check-rendering-tags: $file has $tags $tag but $conditions $condition" >&2
        failures=$((failures + 1))
    fi
    grep -qF '@Test' "$file" || continue
    grep -qE -- "$helpers" "$file" || continue
    if [ "$tags" -eq 0 ] && ! is_exempt "$file"; then
        echo "check-rendering-tags: $file uses a pixel helper but has no $tag and no exemption" >&2
        failures=$((failures + 1))
    fi
done <<< "$files"

while IFS= read -r file; do
    [ -n "$file" ] || continue
    if [ ! -f "$file" ]; then
        echo "check-rendering-tags: exempt file $file does not exist" >&2
        failures=$((failures + 1))
    elif ! grep -qE -- "$helpers" "$file" || grep -qF -- "$tag" "$file"; then
        echo "check-rendering-tags: exempt file $file no longer uses a pixel helper or is tagged; drop it" >&2
        failures=$((failures + 1))
    fi
done <<< "$exempt"

if [ "$failures" -ne 0 ]; then
    echo "check-rendering-tags: $failures problem(s)" >&2
    exit 1
fi
echo "check-rendering-tags: $tagged rendering tags in $tagged_files files, every pixel-helper test file covered"
