#!/bin/bash
# The clean gate (the gate is build and test only (PO decision, 2026-11-21); DECISIONS 2026-11-21), the same on this Mac and in
# .github/workflows/gate.yml, which calls this script.
#   BLOCKING (decides the exit status): `make generate build test` with the timing-budget tests skipped
#     (KITE_SKIP_TIMING_BUDGET_TESTS) and the rendering tests skipped (KITE_SKIP_RENDERING_TESTS; ADR
#     2026-12-03-rendering-tests-do-not-block-the-gate), the per-log warning checks off (CHECK_WARNINGS=true) and the pin checks off
#     (PIN_PREREQ=resolve-pins: the resolve still runs). Compiler settings are the project's own.
#   REPORT (always run afterwards, never change the exit status):
#     timing-budget   the tagged tests (scripts/check-timing-budget-tags.sh), run once; a failing one is rerun alone
#                     once, and both results are reported;
#     rendering       the suites with rendering tests (scripts/check-rendering-tags.sh), run once with the timing-budget
#                     tests skipped; passed and failed test counts, the failed tests named;
#     lint            make lint;
#     verify-pins     make verify-pins;
#     check-warnings  scripts/check-warnings.sh on the blocking output.
# Everything goes to stdout (callers tee it into a log); the summary block, one line per step, comes last and is also
# written to $GATE_SUMMARY (default build/gate-summary.txt). Cleaning the build state is the caller's step.
# Exit status: the blocking step's.
set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root" || exit 1
logs="$root/build/logs/gate"
summary_file=${GATE_SUMMARY:-$root/build/gate-summary.txt}
skip_text='timing budget: skipped where KITE_SKIP_TIMING_BUDGET_TESTS'
rendering_skip_text='rendering: skipped where KITE_SKIP_RENDERING_TESTS'
mkdir -p "$logs" "$(dirname "$summary_file")"
summary=()

record() { # <BLOCKING|REPORT> <name> <exit> <reason>
    summary+=("$(printf 'GATE | %-8s | %-19s | exit %-3s | %s' "$1" "$2" "$3" "$4")")
}

section() { printf '\n==== gate: %s (%s) ====\n' "$1" "$(date '+%F %T')"; }

# Prints "<path> <function>" for every test that carries the timing-budget tag.
tagged_tests() {
    grep -rlF --include='*.swift' '.tags(.timingBudget)' Packages/*/Tests AppTests | grep -v '/TimingBudget\.swift$' \
        | LC_ALL=C sort | while IFS= read -r file; do
            awk -v file="$file" '
                index($0, ".tags(.timingBudget)") { pending = 1 }
                pending && match($0, /func [A-Za-z0-9_]+\(/) {
                    print file " " substr($0, RSTART + 5, RLENGTH - 6); pending = 0
                }' "$file"
        done
}

blocking() {
    section "BLOCKING make generate build test (timing-budget and rendering tests skipped)"
    local start=$SECONDS
    KITE_SKIP_TIMING_BUDGET_TESTS=1 TEST_RUNNER_KITE_SKIP_TIMING_BUDGET_TESTS=1 \
        KITE_SKIP_RENDERING_TESTS=1 TEST_RUNNER_KITE_SKIP_RENDERING_TESTS=1 \
        scripts/run-logged.sh "$logs/blocking.log" -- \
        make generate build test CHECK_WARNINGS=true PIN_PREREQ=resolve-pins
    local status=$? skipped rendering reason
    skipped=$(grep -c "$skip_text" "$logs/blocking.log")
    rendering=$(grep -c "$rendering_skip_text" "$logs/blocking.log")
    if [ "$status" -eq 0 ]; then reason="passed"; else reason=$(grep -E '^make: \*\*\*' "$logs/blocking.log" | tail -1); fi
    record BLOCKING "generate build test" "$status" \
        "${reason:-failed}; $skipped timing-budget tests skipped; $rendering rendering skips; $((SECONDS - start)) s"
    return "$status"
}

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

# Runs the given suites ("<path> <suite>" lines on stdin) once into <log>, the timing-budget tests skipped.
run_rendering() { # <log>
    local log=$1 path suite pkg filters only=() package_suites=""
    while read -r path suite; do
        case $path in
            AppTests/*) only+=("-only-testing:KiteTests/$suite") ;;
            Packages/*)
                pkg=${path#Packages/}
                package_suites+="${pkg%%/*} $suite"$'\n'
                ;;
        esac
    done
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
        # The same flags as `make test` (Makefile XCODEBUILD), without building again.
        xcodebuild -project Kite.xcodeproj -scheme Kite -configuration Debug -destination 'platform=macOS' \
            -derivedDataPath "$(scripts/derived-data-path.sh)" -clonedSourcePackagesDirPath build/SourcePackages \
            -disableAutomaticPackageResolution -skipPackagePluginValidation test-without-building "${only[@]}" \
            >> "$log" 2>&1 < /dev/null
    fi
    unset KITE_SKIP_TIMING_BUDGET_TESTS TEST_RUNNER_KITE_SKIP_TIMING_BUDGET_TESTS
}

rendering_report() {
    section "REPORT rendering tests (never blocking)"
    local suites count passed failed names start=$SECONDS
    suites=$(rendering_suites)
    count=$(grep -c . <<< "$suites")
    run_rendering "$logs/rendering.log" <<< "$suites"
    cat "$logs/rendering.log"
    passed=$(grep -cE 'Test [^ ]+\(.*\) passed after' "$logs/rendering.log")
    failed=$(grep -cE 'Test [^ ]+\(.*\) failed after' "$logs/rendering.log")
    names=$(grep -oE 'Test [^ ]+\(.*\) failed after' "$logs/rendering.log" | sed -E 's/^Test ([^ ]+\().*/\1)/' \
        | LC_ALL=C sort -u | head -10 | tr '\n' ' ')
    if [ "$failed" -eq 0 ] && [ "$passed" -gt 0 ]; then
        record REPORT rendering 0 "$passed passed, 0 failed in $count suites; $((SECONDS - start)) s"
    else
        record REPORT rendering 1 "$passed passed, $failed failed in $count suites${names:+: $names}; $((SECONDS - start)) s"
    fi
}

# Runs the given tests ("<path> <function>" lines on stdin) once into <log>.
run_timing() { # <log>
    local log=$1 path name pkg filters only=() package_tests=""
    while read -r path name; do
        case $path in
            AppTests/*) only+=("-only-testing:KiteTests/$(basename "$path" .swift)/$name()") ;;
            Packages/*)
                pkg=${path#Packages/}
                package_tests+="${pkg%%/*} $(basename "$path" .swift)/$name"$'\n'
                ;;
        esac
    done
    : > "$log"
    # shellcheck disable=SC2013 # package and test names have no spaces
    for pkg in $(cut -d' ' -f1 <<< "$package_tests" | LC_ALL=C sort -u); do
        filters=()
        # shellcheck disable=SC2013
        for name in $(awk -v pkg="$pkg" '$1 == pkg { print $2 }' <<< "$package_tests"); do
            filters+=(--filter "$name")
        done
        swift test --package-path "Packages/$pkg" --only-use-versions-from-resolved-file "${filters[@]}" \
            >> "$log" 2>&1 < /dev/null
    done
    if [ "${#only[@]}" -gt 0 ]; then
        # The same flags as `make test` (Makefile XCODEBUILD), without building again.
        xcodebuild -project Kite.xcodeproj -scheme Kite -configuration Debug -destination 'platform=macOS' \
            -derivedDataPath "$(scripts/derived-data-path.sh)" -clonedSourcePackagesDirPath build/SourcePackages \
            -disableAutomaticPackageResolution -skipPackagePluginValidation test-without-building "${only[@]}" \
            >> "$log" 2>&1 < /dev/null
    fi
}

# Prints "passed|failed|missing <seconds> <first issue>" for one test in a Swift Testing log.
result_of() { # <log> <function>
    local line issue
    line=$(grep -E "Test $2\(\) (passed|failed) after" "$1" | tail -1)
    issue=$(grep -A1 -E "Test $2\(\) recorded an issue" "$1" | sed -n '1s/.*recorded an issue at //p; 2s/^ *↳ */ — /p' \
        | tr -d '\n')
    if [ -z "$line" ]; then echo "missing - ${issue:-no result in the log}"; return; fi
    local verdict seconds
    verdict=$(sed -nE 's/.* (passed|failed) after.*/\1/p' <<< "$line")
    seconds=$(sed -nE 's/.* after ([0-9.]+) seconds.*/\1/p' <<< "$line")
    echo "$verdict ${seconds:--} ${issue}"
}

timing_report() {
    section "REPORT timing-budget tests (full budgets)"
    local tests count failed=() path name verdict seconds issue rerun rerun_seconds details=""
    tests=$(tagged_tests)
    count=$(grep -c . <<< "$tests")
    run_timing "$logs/timing.log" <<< "$tests"
    cat "$logs/timing.log"
    while read -r path name; do
        read -r verdict seconds issue <<< "$(result_of "$logs/timing.log" "$name")"
        [ "$verdict" = passed ] && continue
        section "REPORT timing-budget rerun of $name"
        run_timing "$logs/timing-$name.log" <<< "$path $name"
        cat "$logs/timing-$name.log"
        read -r rerun rerun_seconds _ <<< "$(result_of "$logs/timing-$name.log" "$name")"
        failed+=("$name")
        details+="; $name: $verdict ${seconds}s (${issue:-no issue line}), rerun $rerun ${rerun_seconds}s"
    done <<< "$tests"
    if [ "${#failed[@]}" -eq 0 ]; then
        record REPORT timing-budget 0 "$count of $count passed"
    else
        record REPORT timing-budget 1 "${#failed[@]} of $count failed first$details"
    fi
}

report_make() { # <name> <make target>
    section "REPORT make $2"
    scripts/run-logged.sh "$logs/$2.log" -- make "$2"
    local status=$? reason=passed
    [ "$status" -eq 0 ] || reason=$(grep -vE '^\s*$' "$logs/$2.log" | tail -1 | cut -c1-160)
    record REPORT "$1" "$status" "$reason"
}

warnings_report() {
    section "REPORT check-warnings"
    local status reason=passed
    scripts/check-warnings.sh "$logs/blocking.log" scripts/allowed-warnings.txt > "$logs/warnings.txt" 2>&1
    status=$?
    cat "$logs/warnings.txt"
    [ "$status" -eq 0 ] || reason="$(grep -c 'warning:' "$logs/warnings.txt") unapproved warning lines (fix them)"
    record REPORT check-warnings "$status" "$reason"
}

blocking
gate_status=$?
timing_report
rendering_report
report_make lint lint
report_make verify-pins verify-pins
warnings_report

section "summary"
printf '%s\n' "${summary[@]}" | tee "$summary_file"
exit "$gate_status"
