#!/bin/bash
# Cold-launch measurement (CLAUDE.md §7, budget < 1 s): launches the built app RUNS times as a new process and reads
# the app's own log line "Launch: first window after <ms> ms" (App/Services/LaunchTimer.swift: time from the
# kernel's process start time to the first window's content appearing).
#
# Usage: scripts/measure-launch.sh <path to Kite.app>
# Each run: `log stream` filtered on the app's subsystem (its bundle id, read from the built Info.plist), then the app
# binary with KITE_UNDER_TEST=1 (in-memory settings, no project restore). Only the PID this script started is
# terminated. Exits non-zero if a run exceeds the budget or no launch line appears within the timeout.
set -euo pipefail

readonly RUNS=3
readonly BUDGET_MS=1000
# Time for `log stream` to attach before the app starts, so the launch line is not missed.
readonly LOG_STREAM_SETTLE_SECONDS=2
# Longest wait for the launch line of one run.
readonly LAUNCH_LINE_TIMEOUT_SECONDS=20
# How often the log is checked for the launch line (POLL_INTERVAL_SECONDS = 1 / POLLS_PER_SECOND).
readonly POLLS_PER_SECOND=10
readonly POLL_INTERVAL_SECONDS=0.1
# Pause between runs so the previous process has fully exited.
readonly BETWEEN_RUNS_SECONDS=1
readonly LAUNCH_MESSAGE="Launch: first window after"

app="${1:?usage: $0 <path to Kite.app>}"
plist="$app/Contents/Info.plist"
[[ -f "$plist" ]] || { echo "measure-launch: $plist not found (run make build)" >&2; exit 1; }
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")"
executable="$app/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$plist")"
[[ -x "$executable" ]] || { echo "measure-launch: $executable is not executable" >&2; exit 1; }

work_dir="$(mktemp -d)"
app_pid=""
stream_pid=""
cleanup() {
    [[ -n "$app_pid" ]] && kill "$app_pid" 2>/dev/null || true
    [[ -n "$stream_pid" ]] && kill "$stream_pid" 2>/dev/null || true
    rm -rf "$work_dir"
}
trap cleanup EXIT

# Prints the milliseconds of the first launch line in $1, or nothing.
launch_ms() {
    grep -o "$LAUNCH_MESSAGE [0-9]* ms" "$1" 2>/dev/null | head -n 1 | grep -o '[0-9][0-9]*' || true
}

measure_once() {
    local run="$1" log_file="$work_dir/run-$1.ndjson" ms="" polls=0
    local max_polls=$(( LAUNCH_LINE_TIMEOUT_SECONDS * POLLS_PER_SECOND ))
    log stream --style ndjson --level info \
        --predicate "subsystem == \"$bundle_id\" AND eventMessage BEGINSWITH \"$LAUNCH_MESSAGE\"" \
        > "$log_file" 2>/dev/null &
    stream_pid=$!
    sleep "$LOG_STREAM_SETTLE_SECONDS"
    KITE_UNDER_TEST=1 "$executable" > /dev/null 2>&1 &
    app_pid=$!
    while [[ -z "$ms" ]] && (( polls < max_polls )); do
        sleep "$POLL_INTERVAL_SECONDS"
        ms="$(launch_ms "$log_file")"
        polls=$(( polls + 1 ))
    done
    kill "$app_pid" 2>/dev/null || true
    wait "$app_pid" 2>/dev/null || true
    app_pid=""
    kill "$stream_pid" 2>/dev/null || true
    wait "$stream_pid" 2>/dev/null || true
    stream_pid=""
    if [[ -z "$ms" ]]; then
        echo "measure-launch: run $run: no \"$LAUNCH_MESSAGE\" line from $bundle_id within ${LAUNCH_LINE_TIMEOUT_SECONDS}s" >&2
        return 1
    fi
    echo "$ms"
}

results=()
for (( run = 1; run <= RUNS; run++ )); do
    ms="$(measure_once "$run")" || exit 1
    results+=("$ms")
    sleep "$BETWEEN_RUNS_SECONDS"
done

read -r -a sorted <<< "$(printf '%s\n' "${results[@]}" | sort -n | tr '\n' ' ')"
min="${sorted[0]}"
median="${sorted[$(( RUNS / 2 ))]}"
max="${sorted[$(( RUNS - 1 ))]}"
echo "runs: ${results[*]} ms; min $min median $median max $max"
if (( max >= BUDGET_MS )); then
    echo "measure-launch: budget missed: max $max ms >= $BUDGET_MS ms" >&2
    exit 1
fi
