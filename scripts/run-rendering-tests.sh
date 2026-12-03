#!/bin/bash
# Runs the rendering tests on demand (ADR 2026-12-03-rendering-tests-do-not-block-the-gate): every suite that holds a
# `.tags(.rendering)` test (scripts/check-rendering-tags.sh keeps the tags honest), once, with the timing-budget tests
# skipped. Package suites through `swift test --filter`, app suites through xcodebuild `-only-testing`. A mixed suite
# runs whole, so the counts include its untagged tests.
#   scripts/run-rendering-tests.sh [--without-building] <log>
#   --without-building: xcodebuild `test-without-building` (the gate, after its own build); default `test` (builds).
# Output goes to <log> (overwritten). The last stdout line is
#   "rendering: <passed> passed, <failed> failed in <suites> suites[: <failed tests>]; <seconds> s".
# Exit status: 0 when at least one test passed and none failed, 1 otherwise; 2 on bad usage.
set -uo pipefail

action="test"
if [ "${1:-}" = --without-building ]; then
    action=test-without-building
    shift
fi
[ "$#" -eq 1 ] && [ -n "$1" ] || { echo "usage: scripts/run-rendering-tests.sh [--without-building] <log>" >&2; exit 2; }
log=$1
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root" || exit 1
mkdir -p "$(dirname "$log")" || exit 2
start=$SECONDS

# Prints "<path> <suite>" for every test file with the rendering tag: the suite the tag sits on, or the suite of the
# first tagged test.
rendering_suites() {
    grep -rlF --include='*.swift' '.tags(.rendering)' Packages/*/Tests AppTests | grep -v '/RenderingTest\.swift$' \
        | LC_ALL=C sort | while IFS= read -r file; do
            awk -v file="$file" '
                match($0, /^(final )?(struct|class|enum) [A-Za-z0-9_]+/) {
                    split(substr($0, RSTART, RLENGTH), words, " "); type = words[length(words)]
                    if (pending) { print file " " type; exit }
                }
                /^@Suite\(.*\.tags\(\.rendering\)/ { pending = 1 }
                index($0, ".tags(.rendering)") && !/^@Suite/ && type != "" { print file " " type; exit }
            ' "$file"
        done
}

suites=$(rendering_suites)
count=$(grep -c . <<< "$suites")
only=()
package_suites=""
while read -r path suite; do
    case $path in
        AppTests/*) only+=("-only-testing:KiteTests/$suite") ;;
        Packages/*)
            pkg=${path#Packages/}
            package_suites+="${pkg%%/*} $suite"$'\n'
            ;;
    esac
done <<< "$suites"

: > "$log"
export KITE_SKIP_TIMING_BUDGET_TESTS=1 TEST_RUNNER_KITE_SKIP_TIMING_BUDGET_TESTS=1
# shellcheck disable=SC2013 # package and suite names have no spaces
for pkg in $(cut -d' ' -f1 <<< "$package_suites" | LC_ALL=C sort -u); do
    filters=()
    # shellcheck disable=SC2013
    for suite in $(awk -v pkg="$pkg" '$1 == pkg { print $2 }' <<< "$package_suites"); do
        filters+=(--filter "\\.$suite/")
    done
    swift test --package-path "Packages/$pkg" --only-use-versions-from-resolved-file "${filters[@]}" \
        >> "$log" 2>&1 < /dev/null
done
if [ "${#only[@]}" -gt 0 ]; then
    # The same flags as `make test` (Makefile XCODEBUILD).
    xcodebuild -project Kite.xcodeproj -scheme Kite -configuration Debug -destination 'platform=macOS' \
        -derivedDataPath "$(scripts/derived-data-path.sh)" -clonedSourcePackagesDirPath build/SourcePackages \
        -disableAutomaticPackageResolution -skipPackagePluginValidation "$action" "${only[@]}" \
        >> "$log" 2>&1 < /dev/null
fi

passed=$(grep -cE 'Test [^ ]+\(.*\) passed after' "$log")
failed=$(grep -cE 'Test [^ ]+\(.*\) failed after' "$log")
names=$(grep -oE 'Test [^ ]+\(.*\) failed after' "$log" | sed -E 's/^Test ([^ ]+\().*/\1)/' \
    | LC_ALL=C sort -u | head -10 | tr '\n' ' ')
echo "rendering: $passed passed, $failed failed in $count suites${names:+: ${names% }}; $((SECONDS - start)) s"
[ "$failed" -eq 0 ] && [ "$passed" -gt 0 ]
