#!/bin/bash
# Self-test of scripts/clean-merged.sh, scripts/clean-merged-start.sh and the post-merge and pre-push hooks
# (`make test-ci-scripts`, part of `make test`). Uses a throwaway git repository and HOME in a temp dir (global and
# system git config off), fake worktrees and fake DerivedData folders; no build, no network.
# Removed: a merged, clean, idle worktree with its branch and DerivedData; the DerivedData of a worktree that is gone;
# a leftover build/gate-local/<sha> of a finished gate; the DerivedData of a finished gate whose commit is on main.
# Kept: an unmerged, a fresh, a dirty and a detached worktree and their DerivedData; a running gate (live heavy-slot
# owner) and its DerivedData; a finished gate's DerivedData whose commit is not on main; the main checkout's own
# DerivedData; a folder that only looks like a DerivedData name; anything outside Kite-DerivedData.
# -n removes nothing; every removal is logged. The post-merge hook cleans up after `git merge --ff-only` on main, and
# not on another branch, in a worktree, or with kite.cleanHook false; the pre-push hook cleans up after a main push
# and not after another ref's. Runs shellcheck on the scripts when it is installed.
# Exit status: 0 if every case passes, 1 otherwise.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-clean-merged: mktemp failed" >&2; exit 1; }
sleeper=""
# shellcheck disable=SC2329 # invoked through the EXIT trap
finish() {
    [ -z "$sleeper" ] || kill "$sleeper" 2> /dev/null
    rm -rf "${work:?}"
}
trap finish EXIT
failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }
check() { # <name> <condition command...>
    local name=$1
    shift
    if "$@"; then pass "$name"; else fail "$name"; fi
}
# shellcheck disable=SC2329 # invoked through check
absent() { [ ! -e "$1" ]; }

export HOME="$work/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 LC_ALL=C
unset GIT_DIR GIT_WORK_TREE
dd_root="$HOME/Library/Developer/Kite-DerivedData"
mkdir -p "$dd_root" "$HOME/Library/Developer/Other/keep"
repo="$work/Kite"
mkdir -p "$repo/scripts/git-hooks"
cp "$script_dir/clean-merged.sh" "$script_dir/clean-merged-start.sh" "$script_dir/derived-data-path.sh" "$repo/scripts/"
cp "$script_dir/git-hooks/post-merge" "$script_dir/git-hooks/pre-push" "$repo/scripts/git-hooks/"
chmod +x "$repo/scripts/"*.sh "$repo/scripts/git-hooks/"*
printf 'build/\n.claude/\n' > "$repo/.gitignore"
echo one > "$repo/file.txt"
git -C "$repo" init -q -b main
git -C "$repo" config user.name test
git -C "$repo" config user.email test@example.invalid
git -C "$repo" add -A
git -C "$repo" commit -q -m "chore: one"
first=$(git -C "$repo" rev-parse HEAD)

old() { find "$1" -exec touch -h -t 202001010000 {} + 2> /dev/null; } # older than the 60-minute window
dd_of() { # <path>: derived-data-path.sh's name for it, also for a path that does not exist
    printf '%s/%s-%s\n' "$dd_root" "$(basename "$1")" "$(printf '%s' "$1" | shasum -a 1 | cut -c1-8)"
}
fake_dd() { mkdir -p "$1/Build" && echo cache > "$1/Build/cache" && old "$1"; }
wt="$repo/.claude/worktrees"
add_worktree() { # <name> <file content>: a worktree on branch <name> with one commit, idle, with DerivedData
    git -C "$repo" worktree add -q -b "$1" "$wt/$1" main
    echo "$2" > "$wt/$1/$1.txt"
    git -C "$wt/$1" add -A
    git -C "$wt/$1" commit -q -m "feat: $1"
    old "$wt/$1"
    fake_dd "$(dd_of "$wt/$1")"
}
git_merge() { git -C "$repo" merge -q --ff-only "$1" > /dev/null 2>&1; }

# Worktrees: merged, unmerged, fresh (merged), dirty (merged, an untracked file not in main), detached.
for name in merged unmerged fresh dirty; do add_worktree "$name" "$name"; done
git -C "$repo" merge -q --no-edit merged fresh dirty > /dev/null
touch "$wt/fresh/fresh.txt"
echo scratch > "$wt/dirty/notes.txt"
old "$wt/dirty"
git -C "$repo" worktree add -q --detach "$wt/detached" main
old "$wt/detached"
fake_dd "$(dd_of "$wt/detached")"
merged_dd=$(dd_of "$wt/merged")
# DerivedData of a worktree already gone, a look-alike name, the main checkout's own.
gone_dd=$(dd_of "$wt/gone")
fake_dd "$gone_dd"
fake_dd "$dd_root/gone-00000000"
main_dd=$(dd_of "$repo")
fake_dd "$main_dd"

# Gates: finished on main (leftover worktree + DerivedData), running on main, finished off main.
main_sha=$(git -C "$repo" rev-parse main)
git -C "$repo" checkout -q -b side main
echo side > "$repo/side.txt"
git -C "$repo" add -A
git -C "$repo" commit -q -m "feat: side"
side_sha=$(git -C "$repo" rev-parse HEAD)
git -C "$repo" checkout -q main
gate_dd() { dd_of "$repo/build/gate-local/$1"; }
for sha in "$first" "$main_sha"; do
    git -C "$repo" worktree add -q --detach "$repo/build/gate-local/$sha" "$sha"
    old "$repo/build/gate-local/$sha"
    fake_dd "$(gate_dd "$sha")"
done
fake_dd "$(gate_dd "$side_sha")"
check "DerivedData names match derived-data-path.sh" \
    test "$(gate_dd "$first")" = "$("$repo/scripts/derived-data-path.sh" "$repo/build/gate-local/$first")" \
    -a "$(dd_of "$wt/merged")" = "$("$repo/scripts/derived-data-path.sh" "$wt/merged")"
sleep 600 &
sleeper=$!
mkdir -p "$repo/build/heavy.lock"
echo "gate-local ${main_sha:0:12} pid $sleeper 2026-12-10 10:00:00" > "$repo/build/heavy.lock/owner"

# Dry run: lists, removes nothing, logs nothing.
(cd "$repo" && scripts/clean-merged.sh -n) > "$work/dry.out" 2>&1
check "dry run names the merged worktree" grep -q "^would remove merged (merged)" "$work/dry.out"
check "dry run removes nothing" test -d "$wt/merged" -a -d "$merged_dd" -a -d "$gone_dd" -a -d "$repo/build/gate-local/$first"
check "dry run logs nothing" absent "$repo/build/logs/clean-merged.log"

(cd "$repo" && scripts/clean-merged.sh) > "$work/run.out" 2>&1
check "exits 0" test "$?" -eq 0
check "merged worktree removed" absent "$wt/merged"
check "merged branch removed" test -z "$(git -C "$repo" branch --list merged)"
check "merged worktree's DerivedData removed" absent "$merged_dd"
check "unmerged worktree kept" grep -q "^keep unmerged: unmerged not in main" "$work/run.out"
check "unmerged DerivedData kept" test -d "$(dd_of "$wt/unmerged")"
check "fresh worktree kept" grep -q "^keep fresh: changed in the last 60 min" "$work/run.out"
check "fresh DerivedData kept" test -d "$(dd_of "$wt/fresh")"
check "dirty worktree kept" grep -q "^keep dirty: 1 file(s) not in main" "$work/run.out"
check "dirty file named" grep -q "dirty: notes.txt differs from main" "$work/run.out"
check "detached worktree kept" test -d "$wt/detached" -a -d "$(dd_of "$wt/detached")"
check "DerivedData of a gone worktree removed" absent "$gone_dd"
check "look-alike DerivedData kept" test -d "$dd_root/gone-00000000"
check "main checkout's DerivedData kept" test -d "$main_dd"
check "folder outside Kite-DerivedData kept" test -d "$HOME/Library/Developer/Other/keep"
check "finished gate leftover removed" absent "$repo/build/gate-local/$first"
check "finished gate on main: DerivedData removed" absent "$(gate_dd "$first")"
check "running gate worktree kept" test -d "$repo/build/gate-local/$main_sha"
check "running gate DerivedData kept" test -d "$(gate_dd "$main_sha")"
check "finished gate off main: DerivedData kept" test -d "$(gate_dd "$side_sha")"
check "removals logged" grep -q "removed worktree merged (merged)" "$repo/build/logs/clean-merged.log"
check "DerivedData removal logged" grep -qF "removed $merged_dd" "$repo/build/logs/clean-merged.log"
check "lock released" absent "$repo/build/clean-merged.lock"

# A dead heavy-slot owner: the gate is finished, so it goes.
kill "$sleeper" 2> /dev/null
wait "$sleeper" 2> /dev/null
sleeper=""
(cd "$repo" && scripts/clean-merged.sh) > "$work/run2.out" 2>&1
check "gate with a dead slot owner removed" absent "$repo/build/gate-local/$main_sha"
check "its DerivedData removed" absent "$(gate_dd "$main_sha")"
rm -rf "$repo/build/heavy.lock"

# Hooks. wait_gone <path>: the background run removes it within 30 s.
# shellcheck disable=SC2329 # invoked through check
wait_gone() {
    local i
    for i in $(seq 1 150); do
        [ -e "$1" ] || return 0
        sleep 0.2
    done
    [ "$i" -lt 0 ]
}
idle() { # waits until no clean-merged.sh of this repo runs (the lock is gone)
    local i
    for i in $(seq 1 150); do
        [ -e "$repo/build/clean-merged.lock" ] || return 0
        sleep 0.2
    done
}
git -C "$repo" config core.hooksPath scripts/git-hooks

add_worktree hookoff hookoff
git -C "$repo" config kite.cleanHook false
git_merge hookoff
sleep 1
idle
check "post-merge: off with kite.cleanHook false" test -d "$wt/hookoff"
git -C "$repo" config --unset kite.cleanHook

add_worktree onside onside
git -C "$repo" checkout -q side
git -C "$repo" merge -q --no-edit onside > /dev/null 2>&1
sleep 1
idle
check "post-merge: not on another branch" test -d "$wt/onside"
git -C "$repo" checkout -q main

add_worktree hooked hooked
git -C "$wt/detached" -c core.hooksPath="$repo/scripts/git-hooks" merge -q --ff-only hooked > /dev/null 2>&1
sleep 1
idle
check "post-merge: not in a worktree" test -d "$wt/hooked"
git_merge hooked
check "post-merge: merged worktree removed in the background" wait_gone "$wt/hooked"
check "post-merge: its DerivedData removed" wait_gone "$(dd_of "$wt/hooked")"
check "post-merge: own log" grep -q "post-merge: starting" "$repo/build/logs/clean-merged-hook.log"
idle

add_worktree pushed pushed
git -C "$repo" -c core.hooksPath=/dev/null merge -q --ff-only pushed
pushed_dd=$(dd_of "$wt/pushed")
push_line="refs/heads/side $side_sha refs/heads/side 0000000000000000000000000000000000000000"
(cd "$repo" && printf '%s\n' "$push_line" | scripts/git-hooks/pre-push origin url) > /dev/null 2>&1
check "pre-push: another ref passes" test "$?" -eq 0
sleep 1
idle
check "pre-push: no cleanup for another ref" test -d "$wt/pushed"
main_now=$(git -C "$repo" rev-parse main)
push_line="refs/heads/main $main_now refs/heads/main $first"
(cd "$repo" && printf '%s\n' "$push_line" | scripts/git-hooks/pre-push origin url) > /dev/null 2>&1
check "pre-push: a main push passes" test "$?" -eq 0
check "pre-push: merged worktree removed in the background" wait_gone "$wt/pushed"
check "pre-push: its DerivedData removed" wait_gone "$pushed_dd"
idle

if command -v shellcheck > /dev/null; then
    check shellcheck shellcheck "$script_dir/clean-merged.sh" "$script_dir/clean-merged-start.sh" \
        "$script_dir/git-hooks/post-merge" "$script_dir/git-hooks/pre-push" "$script_dir/test-clean-merged.sh"
fi

if [ "$failures" -eq 0 ]; then
    echo "test-clean-merged: all cases passed"
    exit 0
fi
echo "test-clean-merged: $failures case(s) failed" >&2
exit 1
