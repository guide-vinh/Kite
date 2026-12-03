#!/bin/bash
# Smoke launch of the shipped Kite (brief RELCHECK item 4), run by scripts/dist.sh before anything is published: the
# app is extracted from the final zip into a temporary folder and opened as a new instance (`open -n -F`, Launch
# Services, in front: a background launch opens no window) with a throwaway HOME, CFFIXED_USER_HOME and TMPDIR
# (`open --env`), so it reads and writes none of the user's settings or projects.
#
# Usage:
#   scripts/smoke-launch.sh <zip>
#     Opens the one app of the zip and watches it for KITE_SMOKE_SECONDS (default SMOKE_SECONDS, 15) seconds. Passes
#     when: the process is still alive at the end; it showed an on-screen window (layer 0, CGWindowListCopyWindowInfo
#     by its PID, through osascript; needs no screen recording permission); no new crash report of its executable
#     appeared in the DiagnosticReports folder; neither its output nor `log show` for its PID has a dyld error
#     ("Library not loaded", "Symbol not found", "dyld[": the loader's own messages). Then it quits only that PID
#     (TERM, KILL after QUIT_SECONDS) and removes the temporary folder. The PID is the one process whose executable
#     path (ps comm) is the extracted app's executable.
#     The test copy's window appears in front for those seconds; no other running Kite is touched.
# Overrides (tests): KITE_SMOKE_SECONDS, KITE_SMOKE_CRASH_DIR (default ~/Library/Logs/DiagnosticReports of the real
# home, read before HOME is replaced).
# Exit status: 0 when the launch passes, 1 on a failed check, 2 on bad arguments.
set -u

readonly SMOKE_SECONDS=15
readonly QUIT_SECONDS=5
readonly LAUNCH_SECONDS=10
readonly POLL_SECONDS=1
readonly DYLD_ERROR='Library not loaded|Symbol not found|dyld\['
# Counts the on-screen, layer-0 windows owned by the PID in argv[0].
readonly WINDOW_COUNT_JS='ObjC.import("CoreGraphics");
function run(argv) {
    var pid = parseInt(argv[0], 10);
    var options = $.kCGWindowListOptionOnScreenOnly | $.kCGWindowListExcludeDesktopElements;
    var list = ObjC.castRefToObject($.CGWindowListCopyWindowInfo(options, 0));
    var count = 0;
    for (var i = 0; i < list.count; i++) {
        var window = list.objectAtIndex(i);
        if (window.objectForKey("kCGWindowOwnerPID").intValue === pid
            && window.objectForKey("kCGWindowLayer").intValue === 0) { count++; }
    }
    return String(count);
}'

seconds=${KITE_SMOKE_SECONDS:-$SMOKE_SECONDS}
crash_dir=${KITE_SMOKE_CRASH_DIR:-$HOME/Library/Logs/DiagnosticReports}
work="" pid=""

# shellcheck disable=SC2329 # invoked through the EXIT trap
cleanup() {
    [ -z "$pid" ] || quit_app
    [ -z "$work" ] || rm -rf "$work"
}
trap cleanup EXIT

die() { echo "smoke-launch: $1" >&2; exit "${2:-1}"; }

# Quits only the PID this script started: TERM, then KILL after QUIT_SECONDS.
quit_app() {
    local waited=0
    kill -TERM "$pid" 2> /dev/null
    while kill -0 "$pid" 2> /dev/null && [ "$waited" -lt "$QUIT_SECONDS" ]; do
        sleep "$POLL_SECONDS"
        waited=$((waited + POLL_SECONDS))
    done
    kill -0 "$pid" 2> /dev/null && kill -KILL "$pid" 2> /dev/null
    pid=""
}

window_count() { osascript -l JavaScript -e "$WINDOW_COUNT_JS" "$1" 2> /dev/null || echo 0; }

# The PID of the process whose executable path is $1 (empty while there is none).
pid_of() { ps -axo pid=,comm= | awk -v path="$1" '{ pid = $1; sub(/^ *[0-9]+ /, ""); if ($0 == path) print pid }'; }

# Opens the app with the throwaway home; sets pid, start (for log show) and the marker file (for crash reports).
launch() { # <app>
    local executable home="$work/home" waited=0
    [ -f "$1/Contents/Info.plist" ] || die "no Info.plist in $1"
    executable=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$1/Contents/Info.plist" 2> /dev/null) \
        || die "no CFBundleExecutable in $1"
    [ -x "$1/Contents/MacOS/$executable" ] || die "no executable $executable in $1"
    exe_name=$executable
    mkdir -p "$home/tmp" || die "cannot create $home"
    touch "$work/marker"
    start=$(date '+%Y-%m-%d %H:%M:%S')
    open -n -F --env "HOME=$home" --env "CFFIXED_USER_HOME=$home" --env "TMPDIR=$home/tmp/" \
        --stdout "$work/output.log" --stderr "$work/output.log" "$1" || die "open could not launch $1"
    while [ -z "$pid" ] && [ "$waited" -lt "$LAUNCH_SECONDS" ]; do
        pid=$(pid_of "$1/Contents/MacOS/$executable" | head -n 1)
        [ -n "$pid" ] || { sleep "$POLL_SECONDS"; waited=$((waited + POLL_SECONDS)); }
    done
    [ -n "$pid" ] || die "no process of $1 within ${LAUNCH_SECONDS}s of opening it"
    echo "smoke-launch: opened $executable (pid $pid) with a throwaway home; watching for ${seconds}s"
}

# Watches the process for $seconds: sets windows (the most seen) and alive (1 when it is running at the end).
watch_app() {
    local waited=0 count
    windows=0 alive=1
    while [ "$waited" -lt "$seconds" ]; do
        sleep "$POLL_SECONDS"
        waited=$((waited + POLL_SECONDS))
        kill -0 "$pid" 2> /dev/null || { alive=0; return; }
        count=$(window_count "$pid")
        [[ "$count" =~ ^[0-9]+$ ]] || count=0
        [ "$count" -le "$windows" ] || windows=$count
    done
}

new_crash_reports() {
    [ -d "$crash_dir" ] || return 0
    find "$crash_dir" -maxdepth 1 -newer "$work/marker" \( -name "${exe_name}-*" -o -name "${exe_name}.*" -o -name "${exe_name}_*" \) \
        -print 2> /dev/null
}

dyld_errors() { # <pid>: the dyld lines of the output and of the unified log of that process
    grep -E "$DYLD_ERROR" "$work/output.log"
    log show --style compact --start "$start" --predicate "processID == $1" 2> /dev/null | grep -E "$DYLD_ERROR"
}

main() {
    [ $# -eq 1 ] || die "usage: scripts/smoke-launch.sh <zip>" 2
    [ -f "$1" ] || die "no zip at $1"
    [[ "$seconds" =~ ^[1-9][0-9]*$ ]] || die "KITE_SMOKE_SECONDS must be a positive number of seconds" 2
    local apps launched_pid crashes dyld failed=""
    work=$(mktemp -d) || die "mktemp failed"
    work=$(cd "$work" && pwd -P) || die "cannot enter $work"
    touch "$work/output.log"
    ditto -x -k "$1" "$work/app" || die "ditto cannot extract $1"
    apps=("$work/app"/*.app)
    [ ${#apps[@]} -eq 1 ] && [ -d "${apps[0]}/Contents/MacOS" ] || die "$1 does not hold exactly one app at its top"
    launch "${apps[0]}"
    launched_pid=$pid
    watch_app
    [ "$alive" -eq 1 ] || failed+="the app exited within ${seconds}s"$'\n'
    [ "$windows" -gt 0 ] || [ "$alive" -eq 0 ] || failed+="the app showed no window within ${seconds}s"$'\n'
    quit_app
    crashes=$(new_crash_reports)
    [ -z "$crashes" ] || failed+="new crash report: $crashes"$'\n'
    dyld=$(dyld_errors "$launched_pid")
    [ -z "$dyld" ] || failed+="dyld error: $(printf '%s\n' "$dyld" | head -n 3)"$'\n'
    if [ -n "$failed" ]; then
        echo "smoke-launch: the app's output (last lines):" >&2
        tail -n 20 "$work/output.log" >&2
        die "the smoke launch of $(basename "$1") failed:"$'\n'"${failed%$'\n'}"
    fi
    echo "smoke-launch: passed: alive after ${seconds}s, $windows window(s), no crash report, no dyld error"
}

main "$@"
