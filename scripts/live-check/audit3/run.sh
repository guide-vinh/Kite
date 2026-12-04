#!/bin/bash
# AUDIT3: one classic-mode run of A3.script (step file $1) on the KiteAgentCheck copy, holding build/heavy.lock as
# owner "audit3" for this run only. Touch guard (pattern of idle-window.sh): starts only after 5 s without HID input
# of the person (hardware key, modifier, click, move, scroll: hid-age.swift) on an unlocked screen; stops the harness (SIGINT to its own process group) the moment HID idle drops below 2 s, the
# screen locks, another app stays frontmost 4 s after the copy was, or the run passes 15 min.
# Usage: run.sh <steps file> [light|dark]   (SKIP_BUILD=1 reuses the Debug build of main; KITE_TREE=<worktree> builds
# and runs that checkout's Kite instead of main's, e.g. a fix branch; the heavy lock is always main's)
# Test hosts (AUDIT3 item 8): an `xcodebuild test` host is a Debug Kite.app from DerivedData with Kite's bundle id
# com.kite.app. Hosted tests made it the front app (2026-12-04 22:31:09, SETFRONT pid 668), which the guard reported
# as "com.kite.app" as if it were the person's Kite. A run starts only while no test host runs, and every stop names
# the front app's path, so a test host is never mistaken for the person's Kite again.
set -uo pipefail
STEPS=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
APPEARANCE=${2:-light}
MODE=${MODE:-classic} # MODE=background: the person works; no activation, no window-server input, so no touch guard
COPY_ID=com.kite.app.agentcheck
HERE=$(cd "$(dirname "$0")" && pwd)
WT=$(git -C "$HERE" rev-parse --show-toplevel)
MAIN=$(dirname "$(git -C "$WT" rev-parse --path-format=absolute --git-common-dir)")
LOCK="$MAIN/build/heavy.lock"
LIMIT_S=900
HID_AGE="${TMPDIR:-/tmp}/audit3-hid-age"
hid_idle_ms() { "$HID_AGE"; }
front_bundle() { lsappinfo info -only bundleid "$(lsappinfo front)" | sed -n 's/.*bundleID="\([^"]*\)".*/\1/p'; }
front_path() { lsappinfo info -only bundlepath "$(lsappinfo front)" | sed -n 's/.*bundle path="\([^"]*\)".*/\1/p'; }
# PIDs of running `xcodebuild test` hosts: a DerivedData Kite.app started with the test runner's arguments.
test_host_pids() {
    ps -axo pid=,command= | awk '/\/Kite-DerivedData\/.*\/Kite\.app\/Contents\/MacOS\/Kite / && / -NSTreatUnknownArgumentsAsOpen NO/ {print $1}'
}
screen_locked() { ioreg -n Root -d1 | grep -q '"CGSSessionScreenIsLocked"=Yes'; }
say() { echo "audit3: $*"; }

waited=0
until mkdir "$LOCK" 2> /dev/null; do
    [ "$waited" -lt 1200 ] || { say "heavy lock held by $(cat "$LOCK/owner" 2> /dev/null); not started"; exit 3; }
    sleep 5; waited=$((waited + 5))
done
echo audit3 > "$LOCK/owner"
CHILD=""
cleanup() { rm -f "$LOCK/owner"; rmdir "$LOCK" 2> /dev/null || true; }
trap cleanup EXIT

KITE_TREE=${KITE_TREE:-$MAIN}
cd "$KITE_TREE" || exit 3
swiftc -O "$WT/scripts/live-check/audit3/hid-age.swift" -o "$HID_AGE" || { say "hid-age build failed"; exit 5; }
say "tree $KITE_TREE at $(git rev-parse --short HEAD); steps $STEPS; $APPEARANCE"
if [ "${SKIP_BUILD:-0}" != 1 ]; then
    { make generate > /dev/null && make build > /dev/null; } || { say "app build failed"; exit 5; }
fi
APP="$(scripts/derived-data-path.sh)/Build/Products/Debug/Kite.app"
swift build -c release --package-path "$WT/scripts/live-check" > /dev/null || { say "harness build failed"; exit 5; }
BIN="$(swift build -c release --package-path "$WT/scripts/live-check" --show-bin-path)"

waited=0
until [ "$MODE" = background ] || [ -z "$(test_host_pids)" ]; do
    [ "$waited" -lt 600 ] || { say "a test host still runs after 600 s (pids $(test_host_pids | tr '\n' ' ')); nothing run"; exit 2; }
    sleep 5; waited=$((waited + 5))
done
waited=0
until [ "$MODE" = background ] || { ! screen_locked && [ "$(hid_idle_ms)" -ge 5000 ]; }; do
    [ "$waited" -lt 600 ] || { say "no idle window within 600 s; nothing run"; exit 2; }
    sleep 1; waited=$((waited + 1))
done
say "idle $(hid_idle_ms) ms: starting"
set -m
A3_SCRIPT="$STEPS" "$BIN/kite-live-check" run --app "$APP" --lock-owner audit3 --checks A3.script --mode "$MODE" \
    --round AUDIT3 --appearance "$APPEARANCE" &
CHILD=$!
set +m
start=$(date +%s); seen=0; away=0; reason=""
while kill -0 "$CHILD" 2> /dev/null; do
    if [ "$MODE" = background ]; then
        [ $(($(date +%s) - start)) -le "$LIMIT_S" ] || reason="passed $LIMIT_S s"
        [ -z "$reason" ] || { kill -INT -- "-$CHILD" 2> /dev/null; wait "$CHILD"; say "EXIT stopped"; exit 2; }
        sleep 0.25; continue
    fi
    idle=$(hid_idle_ms)
    [ "$idle" -ge 2000 ] || reason="HID idle $idle ms (the person touched the Mac)"
    front=$(front_bundle)
    if [ "$front" = "$COPY_ID" ]; then seen=1; away=0
    elif [ "$seen" = 1 ] && [ -n "$front" ]; then
        [ "$away" != 0 ] || away=$(date +%s)
        [ $(($(date +%s) - away)) -lt 4 ] || reason="another app ($front at $(front_path)) took the front"
    fi
    ! screen_locked || reason="the screen locked"
    [ $(($(date +%s) - start)) -le "$LIMIT_S" ] || reason="passed $LIMIT_S s"
    if [ -n "$reason" ]; then
        say "STOP: $reason"
        kill -INT -- "-$CHILD" 2> /dev/null || true
        wait "$CHILD"; say "EXIT stopped"; exit 2
    fi
    sleep 0.25
done
wait "$CHILD"; status=$?
say "EXIT $status $(date)"
exit "$status"
