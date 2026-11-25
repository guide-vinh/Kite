#!/bin/bash
# Guard for the timing-budget skip on the gate runner (CI2, DECISIONS 2026-11-21): scans the Swift tests that
# `make test` runs (Packages/*/Tests, AppTests) so that a new wall-clock budget test can neither fail the runner gate
# nor drop out of the local gate.
#   1. Every file that measures elapsed wall-clock time either carries `.tags(.timingBudget)` or is listed in
#      scripts/timing-budget-exempt.txt (reviewed: measures but asserts no budget). Opt-in perf and fuzz files
#      (KITE_PERF_TESTS, the perf reports, LongFuzzConfiguration, the G10 soak's SoakConfiguration) never run in `make test` and are not scanned.
#   2. Every `.tags(.timingBudget)` comes with `.runsTimingBudget` (the shared KITE_SKIP_TIMING_BUDGET_TESTS switch),
#      and the other way round.
#   3. Every exemption names an existing file that still measures time and is not tagged.
#   scripts/check-timing-budget-tags.sh [<root>]   default root: the repository. Prints the tagged test count.
# Exit status: 0 when all hold, 1 otherwise.
set -uo pipefail

root=${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
exempt_list="$root/scripts/timing-budget-exempt.txt"
measures='ContinuousClock\(\)\.measure|clock\.measure|\.now - |timeIntervalSince\(|CFAbsoluteTimeGetCurrent|systemUptime - |ClickPathTimer\(|LatencyMeasurement\.measure'
opt_in='KITE_PERF_TESTS|CorePerfReport\.isEnabled|TermPerfReport\.isEnabled|EditorPerformanceTests\.isEnabled|LongFuzzConfiguration\.|SoakConfiguration\.'
tag='.tags(.timingBudget)'
condition='.runsTimingBudget'

[ -f "$exempt_list" ] || { echo "check-timing-budget-tags: missing $exempt_list" >&2; exit 1; }
cd "$root" || exit 1
failures=0
exempt=$(grep -vE '^(#|$)' "$exempt_list" | cut -d' ' -f1)
is_exempt() { grep -qxF -- "$1" <<< "$exempt"; }

files=$(find Packages/*/Tests AppTests -name '*.swift' -type f 2> /dev/null | LC_ALL=C sort)
tagged=0
while IFS= read -r file; do
    [ -n "$file" ] || continue
    case $file in */TimingBudget.swift) continue ;; esac # the traits' own declaration and its usage comment
    tags=$(grep -cF -- "$tag" "$file")
    conditions=$(grep -cF -- "$condition)" "$file")
    conditions=$((conditions + $(grep -cF -- "$condition," "$file")))
    tagged=$((tagged + tags))
    if [ "$tags" -ne "$conditions" ]; then
        echo "check-timing-budget-tags: $file has $tags $tag but $conditions $condition" >&2
        failures=$((failures + 1))
    fi
    grep -qE -- "$measures" "$file" || continue
    grep -qE -- "$opt_in" "$file" && continue
    if [ "$tags" -eq 0 ] && ! is_exempt "$file"; then
        echo "check-timing-budget-tags: $file measures elapsed time but has no $tag and no exemption" >&2
        failures=$((failures + 1))
    fi
done <<< "$files"

while IFS= read -r file; do
    [ -n "$file" ] || continue
    if [ ! -f "$file" ]; then
        echo "check-timing-budget-tags: exempt file $file does not exist" >&2
        failures=$((failures + 1))
    elif ! grep -qE -- "$measures" "$file" || grep -qF -- "$tag" "$file"; then
        echo "check-timing-budget-tags: exempt file $file no longer measures time or is tagged; drop it" >&2
        failures=$((failures + 1))
    fi
done <<< "$exempt"

if [ "$failures" -ne 0 ]; then
    echo "check-timing-budget-tags: $failures problem(s)" >&2
    exit 1
fi
echo "check-timing-budget-tags: $tagged tagged timing-budget tests, every measuring test file covered"
