#!/bin/bash
# UX1 live-check entry point (brief docs/slp/briefs/UX1-fixes.md, "P7 live-check tool").
#
#   run.sh --self-test              build the tool (heavy lock), run its pure tests; no app, no input
#   run.sh --dry-run <Kite.app>     build the tool (heavy lock), print the plan; nothing launched or copied
#   run.sh --live <Kite.app>        the live run: refused unless build/live-check/UX1.go exists (never created here);
#                                   holds the heavy lock for the whole run; results in build/evidence/UX1-live/<ts>/
#   run.sh --print-command [<app>]  print the exact command the Supervisor runs
#
# Safety: only the renamed copy com.kite.app.agentcheck (PID-addressed) is launched, in a /private/tmp work folder;
# no osascript, no pkill/killall, no defaults write, no make install. The heavy lock is an mkdir lock with an owner
# file, the same protocol as the Lead's heavy-lock.sh, embedded so this script does not depend on a scratchpad.
set -u

TOOL_DIR=$(cd "$(dirname "$0")" && pwd)
CHECKOUT=$(cd "$TOOL_DIR/../../.." && pwd)
# The main checkout (worktrees share it): go file, evidence and the heavy lock live in its build/ folder.
COMMON_GIT=$(git -C "$CHECKOUT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || {
    echo "run.sh: $CHECKOUT is not a git checkout"; exit 64; }
MAIN=$(dirname "$COMMON_GIT")
GO_FILE="$MAIN/build/live-check/UX1.go"
LOCK="$MAIN/build/heavy.lock"
LOCK_WAIT_SECONDS=3600
LOCK_POLL_SECONDS=15
SCRATCH="$CHECKOUT/build/live-check-ux1-tool"
BINARY="$SCRATCH/debug/kite-ux1-check"
COPY_ID=com.kite.app.agentcheck
COPY_EXE=KiteAgentCheckUX1
WORK_PREFIX=/private/tmp/kite-ux1-live-

lock_acquire() { # <label>
    local waited=0
    mkdir -p "$(dirname "$LOCK")"
    until mkdir "$LOCK" 2>/dev/null; do
        if [ "$waited" -ge "$LOCK_WAIT_SECONDS" ]; then
            echo "heavy-lock: timeout after ${LOCK_WAIT_SECONDS}s; held by: $(cat "$LOCK/owner" 2>/dev/null)"
            return 1
        fi
        sleep "$LOCK_POLL_SECONDS"
        waited=$((waited + LOCK_POLL_SECONDS))
    done
    printf '%s pid=%s since=%s\n' "$1" "$$" "$(date '+%Y-%m-%d %H:%M:%S')" > "$LOCK/owner"
    echo "heavy-lock: acquired by $1"
}

lock_release() { # <label>; only the owner releases
    if grep -q "^$1 " "$LOCK/owner" 2>/dev/null; then
        rm -f "$LOCK/owner"
        rmdir "$LOCK"
        echo "heavy-lock: released by $1"
    else
        echo "heavy-lock: not held by $1 (owner: $(cat "$LOCK/owner" 2>/dev/null)); left alone"
    fi
}

build_tool() {
    local label="ux1-livecheck-build-$$"
    lock_acquire "$label" || exit 75
    swift build --package-path "$TOOL_DIR" --scratch-path "$SCRATCH" -Xswiftc -warnings-as-errors
    local status=$?
    lock_release "$label"
    [ "$status" -eq 0 ] || { echo "run.sh: the tool did not build (exit $status)"; exit "$status"; }
}

print_command() { # [app]
    local app=${1:-$MAIN/build/release/Kite.app}
    echo "Supervisor command (after creating $GO_FILE yourself):"
    echo "  bash $TOOL_DIR/run.sh --live $app"
}

# After a live run (also on Ctrl-C): quit a copy still running, by its recorded PID only, after checking that the PID
# is the copy's executable; delete the copy's preferences and saved state; remove the work folders. Never com.kite.app.
emergency_cleanup() {
    local work pid comm
    for work in "${WORK_PREFIX:?}"*; do
        [ -d "$work" ] || continue
        if [ -f "$work/pid" ]; then
            pid=$(tr -cd '0-9' < "$work/pid")
            comm=$(ps -p "$pid" -o comm= 2>/dev/null)
            if [ -n "$pid" ] && [ "${comm##*/}" = "$COPY_EXE" ]; then
                kill -TERM "$pid" 2>/dev/null && echo "cleanup: asked the copy (pid $pid) to quit"
            fi
        fi
        rm -rf -- "${work:?}"
    done
    defaults delete "$COPY_ID" >/dev/null 2>&1
    rm -rf -- "${HOME:?}/Library/Saved Application State/${COPY_ID:?}.savedState" "${HOME:?}/Library/Application Support/${COPY_ID:?}"
}

mode=${1:-}
case "$mode" in
--self-test)
    build_tool
    "$BINARY" --self-test
    status=$?
    print_command
    exit "$status"
    ;;
--dry-run)
    app=${2:?usage: run.sh --dry-run <Kite.app>}
    build_tool
    "$BINARY" --dry-run --app "$app" --go "$GO_FILE" --evidence "$MAIN/build/evidence/UX1-live/<timestamp>"
    status=$?
    print_command "$app"
    exit "$status"
    ;;
--live)
    app=${2:?usage: run.sh --live <Kite.app>}
    if [ ! -f "$GO_FILE" ]; then
        echo "REFUSED: no go file at $GO_FILE (the Supervisor creates it; this script never does)"
        exit 4
    fi
    [ -d "$app/Contents/MacOS" ] || { echo "REFUSED: $app is not an app bundle"; exit 64; }
    build_tool
    run_label="ux1-live-run-$$"
    lock_acquire "$run_label" || exit 75
    trap 'emergency_cleanup; lock_release "$run_label"' EXIT
    trap 'exit 130' INT TERM
    evidence="$MAIN/build/evidence/UX1-live/$(date '+%Y%m%d-%H%M%S')"
    echo "Test windows of the renamed copy ($COPY_EXE) will pop up during the run; do not quit them."
    "$BINARY" --live --app "$app" --go "$GO_FILE" --evidence "$evidence"
    status=$?
    echo "run.sh: exit $status; evidence in $evidence"
    exit "$status"
    ;;
--print-command)
    print_command "${2:-}"
    ;;
*)
    sed -n '2,8p' "$0"
    print_command
    exit 64
    ;;
esac
