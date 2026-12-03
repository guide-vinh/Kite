#!/bin/bash
# Idle memory and CPU of the app with one project window (this repository) and one terminal tab (`make perf-memory`).
#
# Usage: scripts/measure-idle.sh <path to Kite.app>
# Works only on the bench variant (`make build-bench`: bundle id renamed at build time), launched in place (no copy,
# no re-signing); the user's own Kite and its preferences are never touched. Per run:
#   1. reset the bench app's preferences and seed `projects.open` (AppSettings.openProjects: JSON-encoded [URL] stored as
#      Data, see UserDefaultsSettingsStore) with this repository's root, so launch-restore opens it; the Terms &
#      Conditions are pre-accepted by a launch argument (TERMS_ARGUMENTS), so restore does not wait on their dialog;
#   2. `log stream` on the bench subsystem, then launch the bench executable WITHOUT KITE_UNDER_TEST (real settings,
#      project restore), from the repository root like `make perf-launch`;
#   3. wait for "Opened project window" (App) and "Terminal session started, pid N" (TerminalKit, SwiftTermSession)
#      and check that N is a child of the app, has a terminal (tty) and its cwd is the repository root;
#   4. idle IDLE_SECONDS, then memory = `phys_footprint` from `footprint --format bytes -p <pid>`;
#   5. CPU % = (`ps -o cputime=` after - before) / CPU_WINDOW_SECONDS x 100, for the app PID and, separately, the
#      terminal's shell; then check that exactly 1 terminal session was started and its shell is still running;
#   6. terminate only the PID this script started.
# Prints per-run values and min / median / max. The bench preferences and saved state are removed on exit
# (scripts/remove-bench-state.sh, which refuses any bundle id without the bench suffix).
set -euo pipefail

readonly RUNS=3
readonly IDLE_SECONDS=10
readonly CPU_WINDOW_SECONDS=30
# Time for `log stream` to attach before the app starts, so no line is missed.
readonly LOG_STREAM_SETTLE_SECONDS=2
# Longest wait for the project window and its terminal session.
readonly SESSION_TIMEOUT_SECONDS=30
readonly POLL_INTERVAL_SECONDS=0.5
readonly POLLS_PER_SECOND=2
# Pause between runs so the previous process has fully exited.
readonly BETWEEN_RUNS_SECONDS=2
readonly OPEN_PROJECTS_KEY="projects.open"
# AppSettings.acceptedTermsVersion in the argument domain as JSON data (`1000000`: every terms version up to it counts
# as accepted), for this launch only.
readonly TERMS_ARGUMENTS=(-terms.acceptedVersion "<31303030303030>")
readonly WINDOW_MESSAGE="Opened project window"
readonly SESSION_MESSAGE="Terminal session started, pid"
readonly NO_TTY="??"
readonly BYTES_PER_MB=1048576

script_dir="$(cd "$(dirname "$0")" && pwd)"
app="${1:?usage: $0 <path to Kite.app>}"
repo_root="$(git -C "$script_dir" rev-parse --show-toplevel)"

work_dir="$(mktemp -d)"
app_pid=""
stream_pid=""
stop_processes() {
    if [[ -n "$app_pid" ]]; then
        kill "$app_pid" 2>/dev/null || true
        wait "$app_pid" 2>/dev/null || true
        app_pid=""
    fi
    if [[ -n "$stream_pid" ]]; then
        kill "$stream_pid" 2>/dev/null || true
        wait "$stream_pid" 2>/dev/null || true
        stream_pid=""
    fi
}
cleanup() {
    stop_processes
    "$script_dir/remove-bench-state.sh" "$app" || echo "measure-idle: cleanup of the bench state failed" >&2
    rm -rf "$work_dir"
}
plist="$app/Contents/Info.plist"
# Refuses a non-bench app before anything is written or launched.
"$script_dir/remove-bench-state.sh" "$app" || { rm -rf "$work_dir"; exit 1; }
trap cleanup EXIT

bench_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")"
executable="$app/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$plist")"
echo "bench app: $bench_id"

memory=() app_cpu=() shell_cpu=()

# Hex of the JSON `["file:///…/"]` that JSONEncoder writes for a one-element [URL] (path percent-encoded).
open_projects_hex="$(python3 -I -c 'import json, pathlib, sys
print(json.dumps([pathlib.Path(sys.argv[1]).as_uri() + "/"]).encode().hex())' "$repo_root")"

# Seconds of CPU time used so far by $1 (ps prints [[dd-]hh:]mm:ss.cc).
cpu_seconds() {
    ps -o cputime= -p "$1" | awk '{
        n = split($1, part, ":"); s = 0
        for (i = 1; i <= n; i++) { s = s * 60 + part[i] }
        printf "%.2f", s
    }'
}

# Shell PIDs of the terminal sessions logged in $1, one per line.
session_pids() {
    grep -o "$SESSION_MESSAGE [0-9]*" "$1" 2>/dev/null | grep -o '[0-9][0-9]*$' || true
}

# Fails unless $1 is a running child of the app with a terminal and the repository root as its cwd.
check_terminal_shell() {
    local pid="$1" cwd tty
    pgrep -P "$app_pid" | grep -qx "$pid" || { echo "pid $pid is not a child of the app" >&2; return 1; }
    tty="$(ps -o tty= -p "$pid" | tr -d ' ')"
    [[ -n "$tty" && "$tty" != "$NO_TTY" ]] || { echo "pid $pid has no terminal" >&2; return 1; }
    cwd="$(lsof -a -d cwd -p "$pid" -Fn 2>/dev/null | sed -n 's/^n//p' || true)"
    [[ "$cwd" == "$repo_root" ]] || { echo "pid $pid cwd is not the repository root" >&2; return 1; }
}

# Launches the bench app with the repository restored; sets shell_pid to its first terminal session's shell.
launch_with_project() {
    local run="$1" log_file="$2" polls=0 max_polls=$(( SESSION_TIMEOUT_SECONDS * POLLS_PER_SECOND ))
    "$script_dir/remove-bench-state.sh" "$app"
    defaults write "$bench_id" "$OPEN_PROJECTS_KEY" -data "$open_projects_hex"
    log stream --style compact --level debug --predicate \
        "subsystem == \"$bench_id\" AND (eventMessage BEGINSWITH \"$WINDOW_MESSAGE\" OR eventMessage BEGINSWITH \"$SESSION_MESSAGE\")" \
        > "$log_file" 2>/dev/null &
    stream_pid=$!
    sleep "$LOG_STREAM_SETTLE_SECONDS"
    (cd "$repo_root" && exec "$executable" "${TERMS_ARGUMENTS[@]}" > /dev/null 2>&1) &
    app_pid=$!
    shell_pid=""
    while { [[ -z "$shell_pid" ]] || ! grep -q "$WINDOW_MESSAGE" "$log_file"; } && (( polls < max_polls )); do
        sleep "$POLL_INTERVAL_SECONDS"
        shell_pid="$(session_pids "$log_file" | head -n 1)"
        polls=$(( polls + 1 ))
    done
    grep -q "$WINDOW_MESSAGE" "$log_file" || { echo "measure-idle: run $run: no project window" >&2; return 1; }
    [[ -n "$shell_pid" ]] || { echo "measure-idle: run $run: no terminal session" >&2; return 1; }
    check_terminal_shell "$shell_pid" || { echo "measure-idle: run $run: terminal check failed" >&2; return 1; }
}

measure_once() {
    local run="$1" log_file="$work_dir/run-$1.log" bytes app_before shell_before app_after shell_after mb cpu shell
    launch_with_project "$run" "$log_file" || return 1
    echo "run $run: app pid $app_pid; project window opened; terminal shell '$(ps -o args= -p "$shell_pid")'" \
        "(pid $shell_pid, tty $(ps -o tty= -p "$shell_pid" | tr -d ' '), cwd = repo root)"
    sleep "$IDLE_SECONDS"
    bytes="$(footprint --format bytes --noCategories -p "$app_pid" | sed -n 's/^ *phys_footprint: \([0-9]*\) B$/\1/p')"
    [[ -n "$bytes" ]] || { echo "measure-idle: run $run: no phys_footprint from footprint" >&2; return 1; }
    app_before="$(cpu_seconds "$app_pid")"
    shell_before="$(cpu_seconds "$shell_pid")"
    sleep "$CPU_WINDOW_SECONDS"
    app_after="$(cpu_seconds "$app_pid")"
    shell_after="$(cpu_seconds "$shell_pid")"
    [[ "$(session_pids "$log_file" | wc -l | tr -d ' ')" == 1 ]] && check_terminal_shell "$shell_pid" || {
        echo "measure-idle: run $run: expected exactly 1 running terminal session at the end" >&2
        return 1
    }
    stop_processes
    read -r mb cpu shell < <(awk -v b="$bytes" -v mb="$BYTES_PER_MB" -v a0="$app_before" -v a1="$app_after" \
        -v s0="$shell_before" -v s1="$shell_after" -v w="$CPU_WINDOW_SECONDS" \
        'BEGIN { printf "%.1f %.2f %.2f\n", b / mb, (a1 - a0) / w * 100, (s1 - s0) / w * 100 }')
    echo "run $run: memory $mb MB, app CPU $cpu %, terminal shell CPU $shell %"
    memory+=("$mb") app_cpu+=("$cpu") shell_cpu+=("$shell")
}

# min / median / max of the arguments.
spread() {
    local sorted
    read -r -a sorted <<< "$(printf '%s\n' "$@" | sort -n | tr '\n' ' ')"
    echo "min ${sorted[0]} median ${sorted[$(( $# / 2 ))]} max ${sorted[$(( $# - 1 ))]}"
}

for (( run = 1; run <= RUNS; run++ )); do
    measure_once "$run" || {
        echo "measure-idle: run $run log lines:" >&2
        sed 's/^/    /' "$work_dir/run-$run.log" >&2 || true
        exit 1
    }
    sleep "$BETWEEN_RUNS_SECONDS"
done
echo "memory (phys_footprint, MB, after ${IDLE_SECONDS}s idle): $(spread "${memory[@]}")"
echo "app CPU (%, over ${CPU_WINDOW_SECONDS}s idle): $(spread "${app_cpu[@]}")"
echo "terminal shell CPU (%, same window): $(spread "${shell_cpu[@]}")"
