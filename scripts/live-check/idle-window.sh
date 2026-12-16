#!/bin/bash
# IDLEWIN: every live check that needs a real pointer, real keys or a frontmost copy, in ONE idle window the PO grants,
# on the KiteAgentCheck copy (com.kite.app.agentcheck) of the Debug app built from the checkout this script lives in
# (main for a release); never the PO's Kite. Modelled on docs/slp/handoff/work/dtmove/run.sh.
#
#   idle-window.sh --dry-run     builds the app and the harness, makes the copy and the fixtures (live-check dry-run:
#                                nothing launched, no input), lists the checks with a time estimate. Safe while the PO
#                                works.
#   idle-window.sh --background  the proof run while the PO works: the same checks in --mode background; each walks
#                                its setup and stops at its first real input as NOT RUN "needs idle".
#   idle-window.sh               the live pass, ONLY in an idle window the PO granted. Keeps the display awake
#                                (caffeinate -d), waits until the screen is unlocked and the Mac idle 20 s, then runs
#                                in classic mode: part 1 DT.pointer, IW.chatdrop and SP.edge (real-pointer drags,
#                                dragtabs trace recorded) and TT.imagelink (real ⌘-clicks on terminal links), part 2
#                                `--checks idle` (terminal rows C D I L M N
#                                L2.term.keys, TT.fullscreen, TT.fsrestore, then IW.cycle, IW.edit, IW.ctx, IW.term, IW.hunk, SP.keys).
#                                Most important first, so an early stop still yields them.
#
# Stops at once (SIGINT to its own harness process group, which then cleans up) when the touch watch
# (kite-touch-watch: a hardware key, or in part 2 a mouse button, scroll or cursor move) sees the PO, when another app
# stays frontmost IDLE_FRONT_GRACE_S s after the copy was frontmost (relaunches between checks pass the front for a
# moment), when the screen locks, or when a part passes its time limit. IW.edit and IW.term use Copy and Paste on the
# copy's own named pasteboard (Debug copy only, LiveCheckHookPolicy.clipboardName): the PO's clipboard is untouched.
# Evidence: <main checkout>/build/evidence/IDLE-<date>/. It sends no input itself and signals
# no other process. IDLE_TOUCH_WATCH=0 turns the touch watch off (front app, lock and time guards stay). Exit: 0 all
# passed, 1 a check failed, 2 stopped, 3 setup. IDLE_A3_STEPS="<steps file> ..." runs those AUDIT3 A3.script step
# files (scripts/live-check/audit3/steps), one classic part each (limit IDLE_A3_LIMIT_S, default 600 s), instead of
# the checks above; with IDLE_A3_STANDARD=1 the checks above run after them, in the same run.
# HARNESSSTUCK: on the GitHub-hosted runner with KITE_LIVE_CHECK_HOSTED=1 (set by hosted-pointer.sh only) a stopped part
# costs only its own rows: its folder gets stopped.txt with the reason (pointer-verdict.py shows it on its NOT RUN
# rows) and the next parts still run. Everywhere else a stop ends the whole run, as before.
set -euo pipefail

COPY_ID=com.kite.app.agentcheck
NEEDED_IDLE_MS=${IDLE_NEEDED_MS:-20000}
WAIT_LIMIT_S=${IDLE_WAIT_LIMIT_S:-1800}
FRONT_GRACE_S=${IDLE_FRONT_GRACE_S:-4}
PART1_LIMIT_S=300 # TT.imagelink joined part 1 (IMGLINK)
PART2_LIMIT_S=600 # TT.fsrestore joined part 2 (MAXRESTORE)
POLL_S=0.25
MODE=live
CONTINUE_AFTER_STOP=0
if [ "${KITE_LIVE_CHECK_HOSTED:-}" = 1 ] && [ "${RUNNER_ENVIRONMENT:-}" = github-hosted ] \
    && [ "${GITHUB_ACTIONS:-}" = true ]; then
    CONTINUE_AFTER_STOP=1
fi
case "${1:-}" in
    --dry-run) MODE=dry ;;
    --background) MODE=background ;;
    "") ;;
    *) echo "usage: $0 [--dry-run|--background]" >&2; exit 3 ;;
esac

say() { echo "idle-window: $*"; }
die() { echo "idle-window: $*" >&2; exit 3; }
hid_idle_ms() { ioreg -c IOHIDSystem -d 4 | awk '/"HIDIdleTime"/ { printf "%d\n", $NF / 1000000; exit }'; }
front_bundle() { lsappinfo info -only bundleid "$(lsappinfo front)" | sed -n 's/.*bundleID="\([^"]*\)".*/\1/p'; }
screen_locked() { ioreg -n Root -d1 | grep -q '"CGSSessionScreenIsLocked"=Yes'; }

HERE=$(cd "$(dirname "$0")" && pwd)
WORKTREE=$(git -C "$HERE" rev-parse --show-toplevel) || die "not inside a checkout"
cd "$WORKTREE"
MAIN=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")
BRANCH=$(git rev-parse --abbrev-ref HEAD)
APP="$(scripts/derived-data-path.sh)/Build/Products/Debug/Kite.app"
LOCK="$MAIN/build/heavy.lock"
STAMP=$(date +%Y%m%d-%H%M)
EVID="$MAIN/build/evidence/IDLE-$STAMP"
CATALOG="$HERE/Sources/LiveCheckCore/CheckCatalog+IdleWindow.swift"
[ -z "$(git status --porcelain --untracked-files=no)" ] || die "checkout has uncommitted changes"
[ "$BRANCH" = main ] || say "note: building $BRANCH, not main"

say "$BRANCH at $(git rev-parse --short HEAD); building the app (Debug, live-check hooks in) and the harness"
make generate > /dev/null || die "make generate failed"
make build > /dev/null || die "make build failed (see build/logs/build.log)"
make release-build > build/logs/rel.out 2>&1 || { tail -n 60 build/logs/rel.out; die "release-build failed"; }
APP="$WORKTREE/build/release/Kite.app"
[ -d "$APP" ] || die "no Release app at $APP"
[ -d "$APP" ] || die "no app at $APP"
swift build -c release --package-path "$HERE" > /dev/null || die "harness build failed"
BIN="$(swift build -c release --package-path "$HERE" --show-bin-path)"

# The ids and seconds of `idleWindowEstimates`, in run order (part 1, then part 2).
estimate() { grep -o "\"$1\": [0-9]*" "$CATALOG" | head -1 | sed 's/.*: //'; }
PART1="DT.pointer IW.chatdrop SP.edge TT.imagelink"
PART2="C D I L M N L2.term.keys TT.fullscreen TT.fsrestore IW.cycle IW.edit IW.ctx IW.term IW.hunk SP.keys"
list_checks() {
    local total=0 id seconds
    for id in $PART1 $PART2; do
        seconds=$(estimate "$id")
        total=$((total + seconds))
        printf '  %-14s ~%3s s\n' "$id" "$seconds"
    done
    printf '  %-14s ~%3s s (%d min %02d s), plus up to %d s waiting for 20 s idle\n' total "$total" \
        $((total / 60)) $((total % 60)) $((NEEDED_IDLE_MS / 1000))
}

lock_waited=0
until mkdir "$LOCK" 2> /dev/null; do # another heavy job: wait for it (bounded), never take it over
    [ "$lock_waited" -lt "${IDLE_LOCK_WAIT_S:-900}" ] \
        || die "heavy lock $LOCK is held ($(cat "$LOCK/owner" 2> /dev/null)); not started"
    [ $((lock_waited % 60)) != 0 ] || say "waiting for the heavy lock ($(cat "$LOCK/owner" 2> /dev/null))"
    sleep 5
    lock_waited=$((lock_waited + 5))
done
OWNER="idle-window-$$"
echo "$OWNER" > "$LOCK/owner"
CAFFEINATE=""
TRACE=""
WATCH=""
cleanup() {
    [ -z "$WATCH" ] || kill "$WATCH" 2> /dev/null || true
    [ -z "$TRACE" ] || kill "$TRACE" 2> /dev/null || true
    [ -z "$CAFFEINATE" ] || kill "$CAFFEINATE" 2> /dev/null || true
    rm -f "$LOCK/owner"
    rmdir "$LOCK" 2> /dev/null || true
}
trap cleanup EXIT

if [ "$MODE" = dry ]; then
    make live-check-dry-run APP="$APP" || die "live-check-dry-run failed"
    say "dry run done (copy and fixtures made, guard self-test run; nothing launched, no input posted)"
    say "checks, in run order (classic mode):"
    list_checks
    say "live command: $0   (evidence: $MAIN/build/evidence/IDLE-<date>/)"
    exit 0
fi

mkdir -p "$EVID"
{ echo "checked app: ${APP#"$WORKTREE"/}"; plutil -p "$APP/Contents/Info.plist" | grep -E "ShortVersion|BundleVersion"; ls "$APP/Contents/MacOS"; sw_vers; } > "$EVID/app.txt"
summary() { # $1: stop reason or empty
    local file line status
    echo "================ IDLE WINDOW $STAMP ($BRANCH $(git rev-parse --short HEAD), $MODE) ================"
    for file in "$EVID"/*/results.txt; do
        [ -f "$file" ] || continue
        while IFS= read -r line; do
            case "$line" in
                "PASS | "*|"FAIL | "*|"NOT RUN | "*|"PERSON | "*|"NEEDS PERSON | "*) # rows, not the tally
                    echo "$line" | awk -F' \\| ' '{ printf "%-8s %-14s %s\n", $1, $2, substr($4, 1, 90) }' ;;
            esac
        done < "$file"
    done
    status=$(cat "$EVID"/*/results.txt 2> /dev/null | grep -c '^PASS | ' || true)
    echo "passed: $status of $(wc -l < "$EVID/requested.txt" | tr -d ' ')"
    [ -z "$PART_STOPS" ] || echo "PARTS STOPPED (the next parts ran):$PART_STOPS"
    [ -z "${1:-}" ] || echo "STOPPED: $1"
    echo "evidence: $EVID"
}

# Runs one part: $1 name, $2 checks, $3 mode, $4 time limit, $5 touch-watch flags ("-" for none).
run_part() {
    local name=$1 checks=$2 mode=$3 limit=$4 flags=$5 child start seen=0 front away=0 reason="" status=0
    say "part $name: $checks ($mode)"
    if [ "$flags" != "-" ] && [ "${IDLE_TOUCH_WATCH:-1}" != 0 ]; then
        # shellcheck disable=SC2086 # flags is a word list
        "$BIN/kite-touch-watch" $flags > "$EVID/touch-$name.log" &
        WATCH=$!
    fi
    set -m # The harness in its own process group, so a stop reaches it and only it.
    "$BIN/kite-live-check" run --app "$APP" --lock-owner "$OWNER" --checks "$checks" --mode "$mode" \
        --evidence "$EVID/$name" > "$EVID/$name.out" 2>&1 &
    child=$!
    set +m
    start=$(date +%s)
    while kill -0 "$child" 2> /dev/null; do
        if [ -n "$WATCH" ] && ! kill -0 "$WATCH" 2> /dev/null; then
            reason=$(grep '^touched:' "$EVID/touch-$name.log" | sed 's/^touched: //' || true)
            reason=${reason:-"the touch watch stopped"}
        fi
        if [ "$mode" = classic ]; then
            front=$(front_bundle)
            if [ "$front" = "$COPY_ID" ]; then
                seen=1; away=0
            elif [ "$seen" = 1 ] && [ -n "$front" ]; then
                [ "$away" != 0 ] || away=$(date +%s)
                [ $(($(date +%s) - away)) -lt "$FRONT_GRACE_S" ] || reason="another app ($front) took the front"
            fi
            ! screen_locked || reason="the screen locked"
        fi
        [ $(($(date +%s) - start)) -le "$limit" ] || reason="part $name passed ${limit} s"
        if [ -n "$reason" ]; then
            echo "idle-window: STOP: $reason" >&2
            kill -INT -- "-$child" 2> /dev/null || true
            wait "$child" || true
            [ -z "$WATCH" ] || { kill "$WATCH" 2> /dev/null || true; WATCH=""; }
            mkdir -p "$EVID/$name"
            echo "$reason" > "$EVID/$name/stopped.txt"
            if [ "$CONTINUE_AFTER_STOP" = 1 ]; then
                PART_STOPS="$PART_STOPS $name: $reason;"
            else
                STOPPED=$reason
            fi
            return 2
        fi
        sleep "$POLL_S"
    done
    wait "$child" || status=$?
    [ -z "$WATCH" ] || { kill "$WATCH" 2> /dev/null || true; WATCH=""; }
    say "part $name: harness exit $status (0 pass, 1 a check failed, 2 aborted, 3 setup, 4 network)"
    return "$status"
}

# request <part> <check> <name>: one row this run owes. requested.txt is complete before the first check runs, so a part
# that never starts still counts as NOT RUN (pointer-verdict.py).
request() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$EVID/requested.txt"; }
# The name of a step file: its path below audit3/steps ("attention/h1-split"), so equal file names stay apart.
step_name() { case "$1" in */audit3/steps/*) set -- "${1##*/audit3/steps/}" ;; *) set -- "$(basename "$1")" ;; esac; echo "${1%.steps}"; }
step_part() { echo "a3-$(step_name "$1" | tr '/' '-')"; }
if [ -n "${IDLE_A3_STEPS:-}" ] && [ "$MODE" != background ]; then
    for steps in $IDLE_A3_STEPS; do request "$(step_part "$steps")" A3.script "$(step_name "$steps")"; done
fi
if [ -z "${IDLE_A3_STEPS:-}" ] || [ "${IDLE_A3_STANDARD:-0}" = 1 ] || [ "$MODE" = background ]; then
    for id in $PART1; do request 1-pointer "$id" "$id"; done
    for id in $PART2; do request 2-rest "$id" "$id"; done
fi

STOPPED=""
PART_STOPS=""
worst=0
note_status() { [ "$1" -le "$worst" ] || worst=$1; }

if [ "$MODE" = background ]; then
    say "background proof run: every check should end NOT RUN \"needs idle\" at its first real input"
    status=0
    run_part 1-pointer "$(echo "$PART1" | tr ' ' ',')" background "$PART1_LIMIT_S" - || status=$?
    note_status "$status"; status=0
    run_part 2-rest "$(echo "$PART2" | tr ' ' ',')" background "$PART2_LIMIT_S" - || status=$?
    note_status "$status"
    summary ""
    exit "$worst"
fi

caffeinate -d &
CAFFEINATE=$!
say "waiting for an unlocked screen and ${NEEDED_IDLE_MS} ms without input (limit ${WAIT_LIMIT_S} s)"
waited=0
until ! screen_locked && [ "$(hid_idle_ms)" -ge "$NEEDED_IDLE_MS" ]; do
    [ "$waited" -lt "$WAIT_LIMIT_S" ] || die "no idle window within ${WAIT_LIMIT_S} s; nothing run"
    [ $((waited % 30)) != 0 ] || say "  still waiting (idle $(hid_idle_ms) ms)"
    sleep 1
    waited=$((waited + 1))
done
say "idle: starting (stops at once on a touch); evidence in $EVID"

if [ -n "${IDLE_A3_STEPS:-}" ]; then
    # AUDIT3 rows (BASICS): instead of the idle-window checks, one A3.script part per step file (classic mode).
    # The dragtabs trace (Debug builds log it) is kept for these rows too (DROPOPEN4 run 8).
    log stream --style compact --predicate "subsystem == \"$COPY_ID\" AND category == \"dragtabs\"" \
        > "$EVID/dragtabs-a3-$STAMP.log" 2> /dev/null &
    A3_TRACE=$!
    status=0
    for steps in $IDLE_A3_STEPS; do
        [ -f "$steps" ] || die "no step file $steps"
        A3_SCRIPT=$(cd "$(dirname "$steps")" && pwd)/$(basename "$steps") \
            run_part "$(step_part "$steps")" A3.script classic "${IDLE_A3_LIMIT_S:-600}" "" || status=$?
        note_status "$status"; status=0
        [ -z "$STOPPED" ] || break
    done
    kill "$A3_TRACE" 2> /dev/null || true
    if [ "${IDLE_A3_STANDARD:-0}" != 1 ] || [ -n "$STOPPED" ]; then
        summary "$STOPPED"
        exit "$worst"
    fi
fi

log stream --style compact --predicate "subsystem == \"$COPY_ID\" AND category == \"dragtabs\"" \
    > "$EVID/dragtabs-$STAMP.log" 2> /dev/null &
TRACE=$!
status=0
run_part 1-pointer "$(echo "$PART1" | tr ' ' ',')" classic "$PART1_LIMIT_S" --no-pointer || status=$?
kill "$TRACE" 2> /dev/null || true
TRACE=""
note_status "$status"
if [ -z "$STOPPED" ]; then
    status=0
    run_part 2-rest idle classic "$PART2_LIMIT_S" "" || status=$?
    note_status "$status"
fi
summary "$STOPPED"
exit "$worst"
