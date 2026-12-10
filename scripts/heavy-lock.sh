#!/bin/bash
# The heavy-build lock shared with the other project on this Mac (ADR 2026-12-10-shared-heavy-build-lock), so heavy
# steps (builds, test runs, gates) of the two never overlap.
#   scripts/heavy-lock.sh run "<what>" -- <command...>   take the lock (waiting), run the command, release; exits with
#                                                        the command's status
#   scripts/heavy-lock.sh take "<what>"                  take the lock for the calling process (its pid is the owner)
#   scripts/heavy-lock.sh release                        release it, only when the calling process owns it
#   scripts/heavy-lock.sh status                         print "free" (exit 0) or "held: <owner line>" (exit 1)
# Protocol (the other project implements the same): `mkdir <lock>` succeeding takes the lock; <lock>/owner holds one line
# "<project> <pid> <ISO 8601 UTC start> <what>"; release is `rm -rf <lock>`, only while the owner line is ours. A waiter
# polls every HEAVY_LOCK_INTERVAL s (30) and gives up after HEAVY_LOCK_TIMEOUT s (5400, 90 min) with exit 75, nothing
# run. Stale: the owner pid is gone and the owner file (or, without one, the lock dir) is older than
# HEAVY_LOCK_STALE_AGE s (120); a waiter then removes the lock and says so.
# `run` exports HEAVY_LOCK_HELD=<lock>; a nested `run` on the same lock runs its command at once (make inside a gate).
# KITE_HEAVY_LOCK=0 makes `run` run the command without the lock.
# Settings: HEAVY_LOCK_PATH (default $HOME/.cache/heavy-build.lock), HEAVY_LOCK_PROJECT (kite), HEAVY_LOCK_PID (take and
# release: the owner pid, default the caller's), HEAVY_LOCK_INTERVAL, HEAVY_LOCK_TIMEOUT, HEAVY_LOCK_STALE_AGE.
# Exit status: run: the command's; 75 when the wait timed out; 2 on bad usage.
set -uo pipefail

lock=${HEAVY_LOCK_PATH:-$HOME/.cache/heavy-build.lock}
project=${HEAVY_LOCK_PROJECT:-kite}
interval=${HEAVY_LOCK_INTERVAL:-30}
timeout=${HEAVY_LOCK_TIMEOUT:-5400}
stale_age=${HEAVY_LOCK_STALE_AGE:-120}
timeout_status=75
our_line=""

say() { echo "heavy-lock: $*" >&2; }

usage() {
    echo "usage: scripts/heavy-lock.sh run \"<what>\" -- <command...> | take \"<what>\" | release | status" >&2
    exit 2
}

read_owner() { cat "$lock/owner" 2> /dev/null || true; }

# is_stale <owner line>: the owner pid is gone and the owner file (or the lock dir) is older than the stale age.
is_stale() {
    local pid marker modified
    pid=$(printf '%s\n' "$1" | awk '{ print $2 }')
    if [[ "$pid" =~ ^[0-9]+$ ]] && ps -p "$pid" > /dev/null 2>&1; then
        return 1
    fi
    marker="$lock/owner"
    [ -e "$marker" ] || marker=$lock
    modified=$(stat -f %m "$marker" 2> /dev/null) || return 1
    [ $(($(date +%s) - modified)) -ge "$stale_age" ]
}

# remove_stale <owner line>: moves the lock aside only while it still has that owner line, then deletes it.
remove_stale() {
    local aside="$lock.stale.$$"
    [ "$(read_owner)" = "$1" ] || return 1
    mv "$lock" "$aside" 2> /dev/null || return 1
    if [ "$(cat "$aside/owner" 2> /dev/null || true)" != "$1" ]; then # another waiter took it meanwhile: give it back
        mv "$aside" "$lock" 2> /dev/null || say "moved a live lock aside to $aside and could not put it back"
        return 1
    fi
    rm -rf "${aside:?}"
    say "removed the stale lock $lock (owner: ${1:-none})"
}

# acquire <pid> <what>: waits for the lock and writes our owner line; exits 75 on timeout.
acquire() {
    local owner last_owner="-" started=$SECONDS
    mkdir -p "$(dirname "$lock")" || exit 1
    our_line="$project $1 $(date -u '+%Y-%m-%dT%H:%M:%SZ') $2"
    while :; do
        if mkdir "$lock" 2> /dev/null; then
            printf '%s\n' "$our_line" > "$lock/owner"
            say "took $lock: $our_line"
            return 0
        fi
        owner=$(read_owner)
        if is_stale "$owner" && remove_stale "$owner"; then
            continue
        fi
        if [ $((SECONDS - started)) -ge "$timeout" ]; then
            say "gave up after ${timeout}s waiting for $lock (owner: ${owner:-none}); nothing was run"
            exit "$timeout_status"
        fi
        if [ "$owner" != "$last_owner" ]; then
            say "waiting for $lock (owner: ${owner:-none}); checking every ${interval}s"
            last_owner=$owner
        fi
        sleep "$interval"
    done
}

# release_if_ours <owner line>: removes the lock only while its owner line is the given one.
release_if_ours() {
    [ -n "$1" ] || return 0
    if [ "$(read_owner)" = "$1" ]; then
        rm -rf "${lock:?}"
        say "released $lock"
    fi
}

command_run() {
    [ "$#" -ge 3 ] && [ "$2" = "--" ] || usage
    local what=$1
    shift 2
    if [ "${KITE_HEAVY_LOCK:-1}" = 0 ] || [ "${HEAVY_LOCK_HELD:-}" = "$lock" ]; then
        exec "$@"
    fi
    trap 'release_if_ours "$our_line"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    acquire "$$" "$what"
    export HEAVY_LOCK_HELD=$lock
    "$@"
    exit $?
}

command_release() {
    local owner pid=${HEAVY_LOCK_PID:-$PPID}
    owner=$(read_owner)
    if [ "$(printf '%s\n' "$owner" | awk '{ print $1, $2 }')" = "$project $pid" ]; then
        release_if_ours "$owner"
    else
        say "not released: $lock is not held by $project $pid (owner: ${owner:-none})"
        exit 1
    fi
}

command_status() {
    local owner
    if [ ! -d "$lock" ]; then
        echo "free"
        return 0
    fi
    owner=$(read_owner)
    if is_stale "$owner"; then
        echo "held: ${owner:-(no owner line)} (stale)"
    else
        echo "held: ${owner:-(no owner line)}"
    fi
    return 1
}

[ "$#" -ge 1 ] || usage
case "$1" in
    run) shift && command_run "$@" ;;
    take) [ "$#" -eq 2 ] || usage && acquire "${HEAVY_LOCK_PID:-$PPID}" "$2" ;;
    release) [ "$#" -eq 1 ] || usage && command_release ;;
    status) [ "$#" -eq 1 ] || usage && command_status ;;
    *) usage ;;
esac
