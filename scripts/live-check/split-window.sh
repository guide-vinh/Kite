#!/bin/bash
# SPLIT: the editor split's live checks (SP.keys, SP.edge, SP.relaunch) on the KiteAgentCheck copy
# (com.kite.app.agentcheck) of the Debug app built from the checkout this script lives in; never the PO's Kite.
# Modelled on idle-window.sh (IDLEWIN).
#
#   split-window.sh --build       make generate + make build (Debug, live-check hooks in) and the harness (release),
#                                 under a heavy-lock slot (build/tools/heavy-slot.sh) held only while building.
#   split-window.sh --background  the run while the PO works (--mode background): SP.keys and SP.relaunch through AX
#                                 and the copy's command channel; SP.edge ends NOT RUN "needs idle".
#   split-window.sh               the classic run, ONLY with the Mac idle: keeps the display awake, waits until the
#                                 screen is unlocked and the Mac idle 20 s, then runs the three checks in classic mode.
#
# Both runs take the heavy lock (build/heavy.lock, owner split-window-<pid>) only for the run. The classic run stops
# at once (SIGINT to the harness's own process group, which then cleans up) when the touch watch (kite-touch-watch
# --no-pointer: a hardware key) sees the PO, when another app stays frontmost SPLIT_FRONT_GRACE_S s after the copy was
# frontmost, when the screen locks, or after SPLIT_LIMIT_S s. Evidence: <main checkout>/build/evidence/SPLIT-<date>/.
# Exit: 0 all passed, 1 a check failed, 2 stopped, 3 setup.
set -euo pipefail

COPY_ID=com.kite.app.agentcheck
CHECKS=SP.keys,SP.edge,SP.relaunch
NEEDED_IDLE_MS=${SPLIT_NEEDED_MS:-20000}
WAIT_LIMIT_S=${SPLIT_WAIT_LIMIT_S:-1800}
FRONT_GRACE_S=${SPLIT_FRONT_GRACE_S:-4}
LIMIT_S=${SPLIT_LIMIT_S:-420}
LOCK_WAIT_S=${SPLIT_LOCK_WAIT_S:-1800}
POLL_S=0.25
MODE=live
case "${1:-}" in
    --build) MODE=build ;;
    --background) MODE=background ;;
    "") ;;
    *) echo "usage: $0 [--build|--background]" >&2; exit 3 ;;
esac

say() { echo "split-window: $*"; }
die() { echo "split-window: $*" >&2; exit 3; }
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
SLOT_TOOL="$MAIN/build/tools/heavy-slot.sh"
STAMP=$(date +%Y%m%d-%H%M)
EVID="$MAIN/build/evidence/SPLIT-$STAMP"

if [ "$MODE" = build ]; then
    SLOT=$("$SLOT_TOOL" take "split-peer build $$")
    trap '"$SLOT_TOOL" release "$SLOT"' EXIT
    say "$BRANCH at $(git rev-parse --short HEAD); slot $SLOT; building the app and the harness"
    make generate > /dev/null || die "make generate failed"
    make build > /dev/null || die "make build failed (see build/logs/build.log)"
    [ -d "$APP" ] || die "no app at $APP"
    swift build -c release --package-path "$HERE" > /dev/null || die "harness build failed"
    say "built: $APP"
    exit 0
fi

[ -d "$APP" ] || die "no app at $APP (run $0 --build first)"
BIN="$(swift build -c release --package-path "$HERE" --show-bin-path)"
[ -x "$BIN/kite-live-check" ] && [ -x "$BIN/kite-touch-watch" ] || die "harness not built (run $0 --build first)"

waited=0
until mkdir "$LOCK" 2> /dev/null; do # another heavy job: wait for it (bounded), never take it over
    [ "$waited" -lt "$LOCK_WAIT_S" ] || die "heavy lock $LOCK is held ($(cat "$LOCK/owner" 2> /dev/null)); not started"
    [ $((waited % 60)) != 0 ] || say "waiting for the heavy lock ($(cat "$LOCK/owner" 2> /dev/null))"
    sleep 5
    waited=$((waited + 5))
done
OWNER="split-window-$$"
echo "$OWNER" > "$LOCK/owner"
CAFFEINATE=""
WATCH=""
cleanup() {
    [ -z "$WATCH" ] || kill "$WATCH" 2> /dev/null || true
    [ -z "$CAFFEINATE" ] || kill "$CAFFEINATE" 2> /dev/null || true
    rm -f "$LOCK/owner"
    rmdir "$LOCK" 2> /dev/null || true
}
trap cleanup EXIT
mkdir -p "$EVID"

summary() { # $1: stop reason or empty
    echo "================ SPLIT $STAMP ($BRANCH $(git rev-parse --short HEAD), $MODE) ================"
    grep -hE '^(PASS|FAIL|NOT RUN|PERSON|NEEDS PERSON) \| ' "$EVID"/*/results.txt 2> /dev/null || true
    [ -z "${1:-}" ] || echo "STOPPED: $1"
    echo "evidence: $EVID"
}

if [ "$MODE" = background ]; then
    status=0
    "$BIN/kite-live-check" run --app "$APP" --lock-owner "$OWNER" --checks "$CHECKS" --mode background \
        --evidence "$EVID/background" > "$EVID/background.out" 2>&1 || status=$?
    say "harness exit $status (0 pass, 1 a check failed, 2 aborted, 3 setup, 4 network)"
    summary ""
    exit "$status"
fi

caffeinate -d &
CAFFEINATE=$!
say "waiting for an unlocked screen and ${NEEDED_IDLE_MS} ms without input (limit ${WAIT_LIMIT_S} s)"
waited=0
until ! screen_locked && [ "$(hid_idle_ms)" -ge "$NEEDED_IDLE_MS" ]; do
    [ "$waited" -lt "$WAIT_LIMIT_S" ] || die "no idle window within ${WAIT_LIMIT_S} s; nothing run"
    sleep 1
    waited=$((waited + 1))
done
say "idle: starting (stops at once on a touch); evidence in $EVID"

if [ "${SPLIT_TOUCH_WATCH:-1}" != 0 ]; then
    "$BIN/kite-touch-watch" --no-pointer > "$EVID/touch.log" &
    WATCH=$!
fi
set -m # The harness in its own process group, so a stop reaches it and only it.
"$BIN/kite-live-check" run --app "$APP" --lock-owner "$OWNER" --checks "$CHECKS" --mode classic \
    --evidence "$EVID/classic" > "$EVID/classic.out" 2>&1 &
child=$!
set +m
start=$(date +%s)
seen=0
away=0
reason=""
while kill -0 "$child" 2> /dev/null; do
    if [ -n "$WATCH" ] && ! kill -0 "$WATCH" 2> /dev/null; then
        reason=$(grep '^touched:' "$EVID/touch.log" | sed 's/^touched: //' || true)
        reason=${reason:-"the touch watch stopped"}
    fi
    front=$(front_bundle)
    if [ "$front" = "$COPY_ID" ]; then
        seen=1
        away=0
    elif [ "$seen" = 1 ] && [ -n "$front" ]; then
        [ "$away" != 0 ] || away=$(date +%s)
        [ $(($(date +%s) - away)) -lt "$FRONT_GRACE_S" ] || reason="another app ($front) took the front"
    fi
    ! screen_locked || reason="the screen locked"
    [ $(($(date +%s) - start)) -le "$LIMIT_S" ] || reason="the run passed ${LIMIT_S} s"
    if [ -n "$reason" ]; then
        echo "split-window: STOP: $reason" >&2
        kill -INT -- "-$child" 2> /dev/null || true
        wait "$child" || true
        summary "$reason"
        exit 2
    fi
    sleep "$POLL_S"
done
status=0
wait "$child" || status=$?
say "harness exit $status (0 pass, 1 a check failed, 2 aborted, 3 setup, 4 network)"
summary ""
exit "$status"
