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
#     rendering       opt-in (KITE_GATE_RENDERING_REPORT=1; otherwise the line says skipped): the suites with rendering
#                     tests, run once by scripts/run-rendering-tests.sh; passed and failed counts, the failed tests named;
#     lint            make lint;
#     verify-pins     make verify-pins;
#     check-warnings  scripts/check-warnings.sh on the blocking output;
#     test-focus      scripts/check-test-focus.sh: samples of the front app (read-only lsappinfo) taken during the
#                     blocking step; how many had a test host in front, and which tests ran then (brief TESTFOCUS);
#     hosted-only     the `.hostedOnly` tests (AppTests/Support/HostedOnly.swift) by name, skipped with a note; on a
#                     GitHub-hosted runner it is BLOCKING instead: they run alone after the blocking step
#                     (KITE_RUN_HOSTED_ONLY_TESTS=1; ADR 2026-12-09-tests-never-take-the-front).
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

# Prints "<path> <function> <argument labels>" for every test that carries the hostedOnly trait; the labels are those
# of a parameterized test as Swift Testing names it ("byDrop:" for `func f(byDrop: Bool)`), "-" for none.
hosted_only_tests() {
    grep -rlF --include='*.swift' '.hostedOnly' AppTests | grep -v '/HostedOnly\.swift$' \
        | LC_ALL=C sort | while IFS= read -r file; do
            awk -v file="$file" '
                index($0, ".hostedOnly") { pending = 1 }
                pending && match($0, /func [A-Za-z0-9_]+\([^)]*\)/) {
                    sig = substr($0, RSTART + 5, RLENGTH - 5); name = sig; sub(/\(.*/, "", name)
                    params = sig; sub(/^[^(]*\(/, "", params); sub(/\)$/, "", params)
                    labels = ""; n = split(params, parts, ",")
                    for (i = 1; i <= n; i++) {
                        p = parts[i]; sub(/^ +/, "", p); sub(/[ :].*/, "", p); if (p != "") labels = labels p ":"
                    }
                    print file " " name " " (labels == "" ? "-" : labels); pending = 0
                }' "$file"
        done
}

# The hosted-only tests run on a GitHub-hosted runner only (no person at its screen; ADR
# 2026-12-09-tests-never-take-the-front).
hosted_only=0
[ "${RUNNER_ENVIRONMENT:-}" = github-hosted ] && hosted_only=1

blocking() {
    section "BLOCKING make generate build test (timing-budget and rendering tests skipped)"
    local start=$SECONDS
    rm -f "$logs/test-focus.stop"
    scripts/check-test-focus.sh record "$logs/test-focus.tsv" "$logs/test-focus.stop" "$root/build/logs/test-*.log" &
    local focus_pid=$!
    KITE_SKIP_TIMING_BUDGET_TESTS=1 TEST_RUNNER_KITE_SKIP_TIMING_BUDGET_TESTS=1 \
        KITE_SKIP_RENDERING_TESTS=1 TEST_RUNNER_KITE_SKIP_RENDERING_TESTS=1 \
        scripts/run-logged.sh "$logs/blocking.log" -- \
        make generate build test CHECK_WARNINGS=true PIN_PREREQ=resolve-pins
    local status=$? skipped rendering reason
    touch "$logs/test-focus.stop"
    wait "$focus_pid"
    skipped=$(grep -c "$skip_text" "$logs/blocking.log")
    rendering=$(grep -c "$rendering_skip_text" "$logs/blocking.log")
    if [ "$status" -eq 0 ]; then reason="passed"; else reason=$(grep -E '^make: \*\*\*' "$logs/blocking.log" | tail -1); fi
    record BLOCKING "generate build test" "$status" \
        "${reason:-failed}; $skipped timing-budget tests skipped; $rendering rendering skips; $((SECONDS - start)) s"
    return "$status"
}

# Report-only and opt-in: runs only when KITE_GATE_RENDERING_REPORT=1 (it took ~820 s, as long as the blocking step's
# gain); otherwise `make test-rendering` runs the same tests on demand.
rendering_report() {
    if [ "${KITE_GATE_RENDERING_REPORT:-0}" != 1 ]; then
        record REPORT rendering - "skipped (opt-in: KITE_GATE_RENDERING_REPORT=1, or make test-rendering)"
        return
    fi
    section "REPORT rendering tests (never blocking)"
    local result status
    result=$(scripts/run-rendering-tests.sh --without-building "$logs/rendering.log" | tail -1)
    status=$?
    cat "$logs/rendering.log"
    record REPORT rendering "$status" "${result#rendering: }"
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
            -disableAutomaticPackageResolution test-without-building "${only[@]}" \
            >> "$log" 2>&1 < /dev/null
    fi
}

# Prints "passed|failed|missing <seconds> <first issue>" for one test in a Swift Testing log.
result_of() { # <log> <function> [<argument labels>, e.g. "byDrop:"; none when left out]
    local line issue labels=${3:-}
    line=$(grep -E "Test $2\($labels\)( with [0-9]+ test cases?)? (passed|failed) after" "$1" | tail -1)
    issue=$(grep -A1 -E "Test $2\($labels\) recorded an issue" "$1" \
        | sed -nE '1s/.*recorded an issue( with [0-9]+ arguments? .*)? at //p; 2s/^ *↳ */ — /p' | tr -d '\n')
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

# The hosted-only tests (`.hostedOnly`), by name. BLOCKING on a GitHub-hosted runner, where they run once more,
# alone, with KITE_RUN_HOSTED_ONLY_TESTS=1, after the measured blocking step (which skipped them, as `make test` does on
# the person's Mac); elsewhere a REPORT line names them as skipped. Returns the run's status (0 when not run).
hosted_only_step() {
    local tests path name verdict count=0 ran=0 nfailed=0 names="" status=0 only=()
    tests=$(hosted_only_tests)
    while read -r path name labels; do
        [ "$labels" = - ] && labels=""
        [ -n "$name" ] && only+=("-only-testing:KiteTests/$(basename "$path" .swift)/$name($labels)")
    done <<< "$tests"
    if [ "$hosted_only" = 1 ] && [ "${#only[@]}" -gt 0 ]; then
        section "BLOCKING hosted-only tests (GitHub-hosted runner, KITE_RUN_HOSTED_ONLY_TESTS=1)"
        TEST_RUNNER_KITE_RUN_HOSTED_ONLY_TESTS=1 TEST_RUNNER_KITE_TEST_HOST_SCREEN=offscreen \
            KITE_SKIP_TIMING_BUDGET_TESTS=1 TEST_RUNNER_KITE_SKIP_TIMING_BUDGET_TESTS=1 \
            scripts/run-logged.sh "$logs/hosted-only.log" -- \
            xcodebuild -project Kite.xcodeproj -scheme Kite -configuration Debug -destination 'platform=macOS' \
            -derivedDataPath "$(scripts/derived-data-path.sh)" -clonedSourcePackagesDirPath build/SourcePackages \
            -disableAutomaticPackageResolution test-without-building "${only[@]}" < /dev/null
        status=$?
    else
        section "REPORT hosted-only tests (skipped here: not a GitHub-hosted runner)"
    fi
    while read -r path name labels; do
        [ -n "$name" ] || continue
        [ "$labels" = - ] && labels=""
        count=$((count + 1))
        if [ "$hosted_only" = 1 ]; then
            read -r verdict _ <<< "$(result_of "$logs/hosted-only.log" "$name" "$labels")"
            [ "$verdict" = missing ] || ran=$((ran + 1))
            [ "$verdict" = passed ] || nfailed=$((nfailed + 1))
        else
            verdict=skipped
        fi
        echo "hosted-only $verdict $(basename "$path" .swift)/$name($labels)"
        names+="${names:+, }$(basename "$path" .swift)/$name($labels) ($verdict)"
    done <<< "$tests"
    if [ "$hosted_only" = 1 ]; then
        [ "$status" -ne 0 ] || [ "$nfailed" -eq 0 ] || status=1
        record BLOCKING hosted-only "$status" "$count tests, $ran ran, $nfailed failed or missing: ${names:-none}"
    else
        record REPORT hosted-only 0 "$count tests skipped here (hosted only, see build/logs/gate): ${names:-none}"
    fi
    return "$status"
}

# Report only: the front-app samples of the blocking step (scripts/check-test-focus.sh).
focus_report() {
    section "REPORT test-focus"
    scripts/check-test-focus.sh summary "$logs/test-focus.tsv" "$root" > "$logs/test-focus.txt"
    cat "$logs/test-focus.txt"
    local line hits
    line=$(head -1 "$logs/test-focus.txt")
    hits=$(sed -nE 's/.*samples, ([0-9]+) with Kite.s test host.*/\1/p' <<< "$line")
    record REPORT test-focus "$([ "${hits:-1}" = 0 ] && echo 0 || echo 1)" "$(cut -c1-200 <<< "${line#test-focus: }")"
}

# TIMINGLEAK experiment only: machine state between steps.
diag() { # <label>
    section "DIAG $1"
    uptime
    sysctl vm.swapusage
    ps -axo pid,ppid,pcpu,pmem,rss,etime,state,comm | sort -k3 -nr | head -25
    echo "-- test hosts, xctest, spell, text input:"
    ps -axo pid,ppid,pcpu,etime,state,comm | grep -iE 'Kite|xctest|swiftpm|Spell|TextInput|Accessib|ReportCrash|spindump|mds|photoanalysis|mediaanalysis|coreml|siri|intelligence' | grep -v grep
    top -l 2 -s 3 -o cpu -n 15 -stats pid,command,cpu,threads,mem | tail -18
}

feed_probe() { # <label>
    section "DIAG feed probe $1"
    for i in 1 2 3; do
        swift test --package-path Packages/TerminalKit --only-use-versions-from-resolved-file \
            --filter RestoredScrollbackFeedTimingTests/kiteFeedsTheLargestRestoreWithinTheBudget 2>&1 \
            | grep -E 'kite: |kiteFeeds.*(passed|failed) after'
    done
}

blocking
gate_status=$?
diag after-blocking
section "DIAG ProjectWindowReleaseTests alone x8"
for i in 1 2 3 4 5 6 7 8; do
    TEST_RUNNER_KITE_TEST_HOST_SCREEN=offscreen KITE_SKIP_TIMING_BUDGET_TESTS=1 TEST_RUNNER_KITE_SKIP_TIMING_BUDGET_TESTS=1 \
        xcodebuild -project Kite.xcodeproj -scheme Kite -configuration Debug -destination 'platform=macOS' \
        -derivedDataPath "$(scripts/derived-data-path.sh)" -clonedSourcePackagesDirPath build/SourcePackages \
        -disableAutomaticPackageResolution test-without-building -only-testing:KiteTests/ProjectWindowReleaseTests \
        < /dev/null 2>&1 | grep -E 'TIMINGLEAK|aHostedWindowClosedAtOnceIsReleased|Suite ProjectWindowReleaseTests (passed|failed)' | head -80
done
hosted_only_step || gate_status=1
diag after-hosted-only
timing_report
feed_probe after-timing
diag after-timing
sleep 240
diag after-wait
feed_probe after-wait
rendering_report
report_make lint lint
report_make verify-pins verify-pins
warnings_report
focus_report

section "summary"
printf '%s\n' "${summary[@]}" | tee "$summary_file"
exit "$gate_status"
