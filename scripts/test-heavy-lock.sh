#!/bin/bash
# Self-test of scripts/heavy-lock.sh (`make test-ci-scripts`, part of `make test`; ADR
# 2026-12-10-shared-heavy-build-lock). The lock is always a path in a temp dir (HEAVY_LOCK_PATH), never the real one.
# Cases: run takes the lock, writes the owner line, passes the command's status and releases; a nested run on the same
# lock runs at once; KITE_HEAVY_LOCK=0 runs without the lock; a waiter waits for a live owner and takes the lock when it
# is freed; it gives up with 75 after the timeout without running the command; a stale lock (pid gone, old) is taken
# over and logged; a lock of a gone pid that is still young is not; a live owner is never removed; release only frees
# our own lock; take/release/status; bad usage exits 2. Runs shellcheck when it is installed.
# Exit status: 0 if every case passes, 1 otherwise.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
lock_script="$script_dir/heavy-lock.sh"
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-heavy-lock: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }
check() { # <name> <condition command...>
    local name=$1
    shift
    if "$@"; then pass "$name"; else fail "$name"; fi
}
expect_status() { # <expected> <name>
    if [ "$status" -eq "$1" ]; then pass "$2"; else fail "$2" "exit $status, expected $1"; fi
}

unset HEAVY_LOCK_HELD KITE_HEAVY_LOCK HEAVY_LOCK_PID HEAVY_LOCK_PROJECT
lock="$work/cache/heavy-build.lock"
export HEAVY_LOCK_PATH=$lock HEAVY_LOCK_INTERVAL=1 HEAVY_LOCK_TIMEOUT=30 HEAVY_LOCK_STALE_AGE=120

lk() { # <args...>: runs heavy-lock.sh; status in $status, stdout+stderr in $work/out
    "$lock_script" "$@" > "$work/out" 2>&1 < /dev/null
    status=$?
}
# A pid that is surely gone: a finished background job's.
gone_pid() { sleep 0 & wait $! 2> /dev/null; echo $!; }
age() { touch -t "$(date -v-"$1"S '+%Y%m%d%H%M.%S')" "$2"; } # <seconds> <path>: sets its mtime that far back

# run: takes, runs with the owner line written, passes the status, releases.
# shellcheck disable=SC2016 # expanded by the inner shell
lk run "unit test" -- bash -c 'cat "$HEAVY_LOCK_PATH/owner"; echo "held=$HEAVY_LOCK_HELD"; exit 7'
expect_status 7 "run passes the command's exit status"
check "the parent folder is made" test -d "$work/cache"
check "the owner line is project pid ISO-time what" \
    grep -qE '^kite [0-9]+ [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z unit test$' "$work/out"
check "the command sees HEAVY_LOCK_HELD" grep -qxF "held=$lock" "$work/out"
check "released after the command" test ! -e "$lock"

# shellcheck disable=SC2016 # expanded by the inner shell
lk run "outer" -- "$lock_script" run "inner" -- bash -c 'test -d "$HEAVY_LOCK_PATH" && echo inner-ran'
expect_status 0 "a nested run on the same lock does not wait for itself"
check "the nested command ran" grep -qxF inner-ran "$work/out"
check "released after the nested run" test ! -e "$lock"

mkdir -p "$lock" && echo "probe 1 2026-12-10T00:00:00Z other" > "$lock/owner"
KITE_HEAVY_LOCK=0 lk run "off" -- echo ran-unlocked
expect_status 0 "KITE_HEAVY_LOCK=0 runs without the lock"
check "the unlocked command ran" grep -qxF ran-unlocked "$work/out"
check "the unlocked run leaves the other owner's lock" grep -qF "probe 1" "$lock/owner"
rm -rf "$lock"

# A live owner: a background process that holds the lock (its own pid in the owner line), freed after 2 s.
sleep 30 &
live=$!
mkdir -p "$lock" && echo "probe $live 2026-12-10T00:00:00Z live build" > "$lock/owner"
age 600 "$lock/owner"
(sleep 2 && rm -rf "$lock") &
started=$SECONDS
lk run "waiter" -- echo waiter-ran
wait $! 2> /dev/null
expect_status 0 "a waiter takes the lock once it is freed"
check "it waited" test $((SECONDS - started)) -ge 2
check "it says whom it waits for" grep -qF "waiting for $lock (owner: probe $live" "$work/out"
check "the waiter's command ran" grep -qxF waiter-ran "$work/out"
check "an old lock of a live pid is not called stale" bash -c "! grep -qF 'stale' '$work/out'"

mkdir -p "$lock" && echo "probe $live 2026-12-10T00:00:00Z live build" > "$lock/owner"
age 600 "$lock/owner"
HEAVY_LOCK_TIMEOUT=2 lk run "impatient" -- echo must-not-run
expect_status 75 "gives up with 75 after the timeout"
check "says it gave up and ran nothing" grep -qF "gave up after 2s" "$work/out"
check "the command did not run" bash -c "! grep -qF must-not-run '$work/out'"
check "a live owner's lock is never removed" grep -qxF "probe $live 2026-12-10T00:00:00Z live build" "$lock/owner"
lk status
expect_status 1 "status of a held lock exits 1"
check "status names the owner" grep -qxF "held: probe $live 2026-12-10T00:00:00Z live build" "$work/out"
lk release
expect_status 1 "release refuses another owner's lock"
check "that lock stays" test -e "$lock/owner"
kill "$live" 2> /dev/null
wait "$live" 2> /dev/null
rm -rf "$lock"

# Stale: the owner pid is gone and the owner file is older than the stale age.
dead=$(gone_pid)
mkdir -p "$lock" && echo "probe $dead 2026-12-10T00:00:00Z crashed" > "$lock/owner"
age 300 "$lock/owner"
lk status
check "status marks a stale lock" grep -qxF "held: probe $dead 2026-12-10T00:00:00Z crashed (stale)" "$work/out"
lk run "after crash" -- echo took-over
expect_status 0 "a stale lock is taken over"
check "the takeover is logged" grep -qF "removed the stale lock $lock (owner: probe $dead" "$work/out"
check "the command ran after the takeover" grep -qxF took-over "$work/out"
check "nothing is left aside" bash -c "! ls -d '$lock'.stale.* > /dev/null 2>&1"

mkdir -p "$lock"
age 300 "$lock"
lk run "after an empty lock" -- echo took-empty
expect_status 0 "an old lock without an owner file is stale"

dead=$(gone_pid)
mkdir -p "$lock" && echo "probe $dead 2026-12-10T00:00:00Z just started" > "$lock/owner"
HEAVY_LOCK_TIMEOUT=2 lk run "too soon" -- echo must-not-run
expect_status 75 "a gone pid's lock younger than the stale age is not taken over"
check "that young lock stays" grep -qF "just started" "$lock/owner"
rm -rf "$lock"

# take / release / status from one caller (the owner pid is the caller's).
lk status
expect_status 0 "status of a free lock exits 0"
check "status says free" grep -qxF free "$work/out"
HEAVY_LOCK_PID=$$ lk take "manual"
expect_status 0 "take takes a free lock"
check "take writes the caller's pid" grep -qE "^kite $$ .* manual$" "$lock/owner"
HEAVY_LOCK_PID=1 lk release
expect_status 1 "release by another pid is refused"
check "the lock stays after a refused release" test -e "$lock/owner"
HEAVY_LOCK_PID=$$ lk release
expect_status 0 "release by the owner passes"
check "release frees the lock" test ! -e "$lock"

lk
expect_status 2 "no arguments exits 2"
lk run "no command" --
expect_status 2 "run without a command exits 2"
lk run "no separator" echo x
expect_status 2 "run without -- exits 2"
lk frobnicate
expect_status 2 "an unknown command exits 2"

if command -v shellcheck > /dev/null 2>&1; then
    if shellcheck "$lock_script" "$script_dir/test-heavy-lock.sh"; then pass "shellcheck"; else fail "shellcheck"; fi
fi

if [ "$failures" -eq 0 ]; then echo "test-heavy-lock: all cases passed"; else echo "test-heavy-lock: $failures failed"; fi
[ "$failures" -eq 0 ]
