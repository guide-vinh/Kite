#!/bin/bash
# Cold-launch measurement (CLAUDE.md §7, budget < 1 s): launches the built app RUNS times as a new process and reads
# the app's own log line "Launch: first window after <ms> ms" (App/Services/Window/LaunchTimer.swift: time from the
# kernel's process start time to the first window's content appearing).
#
# Usage: scripts/measure-launch.sh <path to Kite.app>
# Each run: `log stream` filtered on the app's subsystem (its bundle id, read from the built Info.plist), then the app
# started through LaunchServices as a new instance (`open -n -a <app> --env KITE_UNDER_TEST=1`: in-memory settings,
# no project restore). A binary started directly from an agent shell never got a window (no Launch line; report
# docs/slp/reports/2026-12-05-soak2.md, "Caveat on the harness"). The kernel's process start is still the start, so
# the LaunchServices hand-off before exec is not counted. The PID of the run is the new process of this app's
# executable (compared with those running before the launch); only that PID is terminated. Each run prints its
# launch line on stderr. Exits non-zero if a run exceeds the budget or no launch line appears within the timeout.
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
# Longest wait for the started process to appear, and for it to exit after it is terminated.
readonly PROCESS_WAIT_POLLS=50
readonly LAUNCH_MESSAGE="Launch: first window after"

app="${1:?usage: $0 <path to Kite.app>}"
# Absolute and with symlinks resolved, as the process table names the executable of an app LaunchServices started.
app="$(cd "$app" 2>/dev/null && pwd -P)" || { echo "measure-launch: ${1} not found (run make build)" >&2; exit 1; }
plist="$app/Contents/Info.plist"
[[ -f "$plist" ]] || { echo "measure-launch: $plist not found (run make build)" >&2; exit 1; }
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")"
executable="$app/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$plist")"
[[ -x "$executable" ]] || { echo "measure-launch: $executable is not executable" >&2; exit 1; }

work_dir="$(mktemp -d)"
app_pid=""
stream_pid=""
cleanup() {
    stop_app
    [[ -n "$stream_pid" ]] && kill "$stream_pid" 2>/dev/null || true
    rm -rf "$work_dir"
}
trap cleanup EXIT

# Prints the milliseconds of the first launch line in $1, or nothing.
launch_ms() {
    grep -o "$LAUNCH_MESSAGE [0-9]* ms" "$1" 2>/dev/null | head -n 1 | grep -o '[0-9][0-9]*' || true
}

# PIDs of running processes of this app's executable, one per line.
executable_pids() {
    ps -axo pid=,comm= | awk -v exe="$executable" '{ pid = $1; sub(/^ *[0-9]+ /, ""); if ($0 == exe) print pid }'
}

# Prints the PID among executable_pids that is not listed in the file $1 (those before the launch), waiting for it
# to appear.
started_pid() {
    local before_file="$1" pid="" polls=0
    while [[ -z "$pid" ]] && (( polls < PROCESS_WAIT_POLLS )); do
        pid="$(executable_pids | grep -vxF -f "$before_file" | head -n 1 || true)"
        [[ -n "$pid" ]] || sleep "$POLL_INTERVAL_SECONDS"
        polls=$(( polls + 1 ))
    done
    echo "$pid"
}

# Terminates the PID this script started (not its child: LaunchServices started it) and waits for it to exit.
stop_app() {
    local polls=0
    [[ -n "$app_pid" ]] || return 0
    kill "$app_pid" 2>/dev/null || true
    while kill -0 "$app_pid" 2>/dev/null && (( polls < PROCESS_WAIT_POLLS )); do
        sleep "$POLL_INTERVAL_SECONDS"
        polls=$(( polls + 1 ))
    done
    app_pid=""
}

measure_once() {
    local run="$1" log_file="$work_dir/run-$1.ndjson" ms="" polls=0 pid_of_run=""
    local max_polls=$(( LAUNCH_LINE_TIMEOUT_SECONDS * POLLS_PER_SECOND ))
    log stream --style ndjson --level info \
        --predicate "subsystem == \"$bundle_id\" AND eventMessage BEGINSWITH \"$LAUNCH_MESSAGE\"" \
        > "$log_file" 2>/dev/null &
    stream_pid=$!
    sleep "$LOG_STREAM_SETTLE_SECONDS"
    executable_pids > "$work_dir/before-$run"
    open -n -a "$app" --env KITE_UNDER_TEST=1
    app_pid="$(started_pid "$work_dir/before-$run")"
    pid_of_run="$app_pid"
    [[ -n "$app_pid" ]] || echo "measure-launch: run $run: no new process of $executable" >&2
    while [[ -z "$ms" ]] && (( polls < max_polls )); do
        sleep "$POLL_INTERVAL_SECONDS"
        ms="$(launch_ms "$log_file")"
        polls=$(( polls + 1 ))
    done
    stop_app
    kill "$stream_pid" 2>/dev/null || true
    wait "$stream_pid" 2>/dev/null || true
    stream_pid=""
    if [[ -z "$ms" ]]; then
        echo "measure-launch: run $run: no \"$LAUNCH_MESSAGE\" line from $bundle_id within ${LAUNCH_LINE_TIMEOUT_SECONDS}s" >&2
        return 1
    fi
    echo "run $run (pid ${pid_of_run:-?}): $LAUNCH_MESSAGE $ms ms" >&2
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
