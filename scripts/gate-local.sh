#!/bin/bash
# The local clean gate (ADR 2026-12-03-the-gate-runs-locally): runs scripts/gate.sh for one commit on this Mac.
#   scripts/gate-local.sh <ref> [<log-dir>]
# Resolves <ref> to a commit, adds a clean detached worktree of it at <build>/gate-local/<sha>, takes a heavy slot,
# runs that commit's scripts/gate.sh there in a new session without a terminal (as .github/workflows/gate.yml does),
# tees the output into <log-dir>/gate.log, writes the result record <build>/gate-results/<sha>.txt, then removes the
# worktree and its DerivedData (the log and the record stay). <build> is the main checkout's build folder (the parent
# of `git rev-parse --git-common-dir`), shared by every worktree. <log-dir> defaults to <build>/gate-results/<sha>;
# a relative <log-dir> is taken from the current directory and made absolute.
# Record lines: "sha: <full sha>", "ref: <ref>", "date: <UTC ISO 8601>", "exit: <status>", "log: <path>",
# "summary:" and gate.sh's summary block. scripts/pre-push-gate.sh accepts a push of main only with "exit: 0".
# Shared lock: the whole run holds the heavy-build lock shared with the other project on this Mac (scripts/heavy-lock.sh,
# ADR 2026-12-10-shared-heavy-build-lock; waits up to 90 min, then exits 75 with nothing run); the gate's make build and
# make test see it held and do not take it again. KITE_HEAVY_LOCK=0 runs without it.
# Heavy slot: inside the shared lock, <build>/heavy.lock only; without it, the first free of <build>/heavy.lock and
# <build>/heavy.lock.2 (a directory made with mkdir, an "owner" file inside). Waited for every KITE_GATE_LOCK_INTERVAL
# seconds (default 15), released on exit. Do not hold a slot yourself while calling this script.
# Overridable for tests: KITE_GATE_BUILD_DIR (<build>), KITE_GATE_LOCAL_GATE (the gate command, run in the worktree;
# default scripts/gate.sh), KITE_GATE_LOCK_INTERVAL.
# Exit status: gate.sh's; 2 on bad usage or a ref that is not a commit; 1 when the worktree cannot be made; 75 when the
# shared lock was not free within its wait.
set -uo pipefail

usage() {
    echo "usage: scripts/gate-local.sh <ref> [<log-dir>]" >&2
    exit 2
}

[ "$#" -ge 1 ] && [ "$#" -le 2 ] && [ -n "$1" ] || usage
ref=$1
sha=$(git rev-parse --verify --quiet "$ref^{commit}") || {
    echo "gate-local: '$ref' is not a commit" >&2
    exit 2
}
# Once, before anything else: run this script again under the shared lock (heavy-lock.sh passes through when it is
# already held by a caller, and runs without it when KITE_HEAVY_LOCK=0).
if [ -z "${KITE_GATE_LOCAL_LOCKED:-}" ]; then
    export KITE_GATE_LOCAL_LOCKED=1
    exec "$(dirname "${BASH_SOURCE[0]}")/heavy-lock.sh" run "gate-local ${sha:0:12} ($ref)" -- "${BASH_SOURCE[0]}" "$@"
fi
unset KITE_GATE_LOCAL_LOCKED # a gate-local inside the gate (its self-test) takes its own lock
common=$(cd "$(git rev-parse --git-common-dir)" && pwd -P) || exit 1
build=${KITE_GATE_BUILD_DIR:-$(dirname "$common")/build}
results="$build/gate-results"
log_dir=${2:-$results/$sha}
worktree="$build/gate-local/$sha"
gate_command=${KITE_GATE_LOCAL_GATE:-scripts/gate.sh}
lock_interval=${KITE_GATE_LOCK_INTERVAL:-15}
slot=""
worktree_added=""

if [ -z "${SSH_AUTH_SOCK:-}" ]; then # a package fetch may use the login session's ssh agent
    SSH_AUTH_SOCK=$(launchctl getenv SSH_AUTH_SOCK 2> /dev/null || true)
    export SSH_AUTH_SOCK
fi

slots=("$build/heavy.lock" "$build/heavy.lock.2")
if [ -n "${HEAVY_LOCK_HELD:-}" ]; then # the shared lock already keeps every other heavy run out: one slot is enough
    slots=("$build/heavy.lock")
fi

take_slot() {
    local candidate
    while :; do
        for candidate in "${slots[@]}"; do
            if mkdir "$candidate" 2> /dev/null; then
                echo "gate-local ${sha:0:12} pid $$ $(date '+%F %T')" > "$candidate/owner"
                slot=$candidate
                echo "gate-local: took $slot"
                return
            fi
        done
        echo "gate-local: no heavy slot is free (${slots[*]}); waiting ${lock_interval}s"
        sleep "$lock_interval"
    done
}

# shellcheck disable=SC2329 # invoked through cleanup (the EXIT trap)
remove_worktree() {
    [ -n "$worktree_added" ] || return 0
    local derived
    derived=$("$worktree/scripts/derived-data-path.sh" "$worktree" 2> /dev/null) || derived=""
    git worktree remove --force "$worktree" || echo "gate-local: could not remove the worktree $worktree" >&2
    if [ -n "$derived" ]; then
        rm -rf "${derived:?}"
    fi
    worktree_added=""
}

# shellcheck disable=SC2329 # invoked through the EXIT trap
cleanup() {
    remove_worktree
    if [ -n "$slot" ]; then
        rm -f "$slot/owner"
        rmdir "$slot" 2> /dev/null
        slot=""
    fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM

mkdir -p "$build/gate-local" "$results" "$log_dir" || exit 1
# Absolute from here on: the gate runs in the worktree, so a relative log dir would land inside it (and be lost).
log_dir=$(cd "$log_dir" && pwd -P) || exit 1
take_slot
if [ -e "$worktree" ]; then # left behind by an interrupted run of the same commit
    git worktree remove --force "$worktree" 2> /dev/null || rm -rf "${worktree:?}"
    git worktree prune
fi
git worktree add --detach --quiet "$worktree" "$sha" || {
    echo "gate-local: could not add a worktree of $sha at $worktree" >&2
    exit 1
}
worktree_added=1

echo "gate-local: gating $ref ($sha) in $worktree; log $log_dir/gate.log"
(
    cd "$worktree" || exit 1
    # A new session without a controlling terminal (see gate.yml): real-shell tests otherwise stop on SIGTTOU.
    GATE_SUMMARY="$log_dir/gate-summary.txt" python3 -I -c \
        'import os, sys; os.setsid(); os.execvp(sys.argv[1], sys.argv[1:])' "$gate_command" < /dev/null 2>&1
) | tee "$log_dir/gate.log"
status=${PIPESTATUS[0]}

record="$results/$sha.txt"
{
    echo "sha: $sha"
    echo "ref: $ref"
    echo "date: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    echo "exit: $status"
    echo "log: $log_dir/gate.log"
    echo "summary:"
    cat "$log_dir/gate-summary.txt" 2> /dev/null || echo "(no summary: the gate stopped before it)"
} > "$record.tmp" && mv "$record.tmp" "$record"
echo "gate-local: exit $status; record $record"
exit "$status"
