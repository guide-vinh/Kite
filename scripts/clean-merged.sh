#!/bin/bash
# Cleans up after merges into main (ADR 2026-12-10-clean-up-after-every-merge, CLAUDE.md §9.9), run by
# scripts/git-hooks/post-merge and scripts/git-hooks/pre-push, or by hand:
#   scripts/clean-merged.sh [-n] [--into <branch>]
# Removes, in the main checkout of the repository it is run in (the parent of `git rev-parse --git-common-dir`):
#   1. each worktree under .claude/worktrees/ whose branch is an ancestor of <branch> (default main), whose changed or
#      untracked files outside build/ are all byte-identical to <branch>, and where nothing (outside build/, .build/,
#      .git) changed in the last 60 minutes (a running agent's worktree is never taken); then its branch and its
#      DerivedData folder (scripts/derived-data-path.sh's name);
#   2. the DerivedData folder of a worktree under .claude/worktrees/ that no longer exists;
#   3. build/gate-local/<sha> leftovers of finished gates (scripts/gate-local.sh removes its worktree itself, unless
#      it was interrupted);
#   4. the DerivedData folder of a gate run (<sha>-<hash>, the name of build/gate-local/<sha>) whose commit is in
#      <branch>.
# A gate counts as running, and its worktree and DerivedData are kept, while a heavy slot's owner file
# (build/heavy.lock*/owner) names its sha with a live pid, a process's command line holds its sha, or a file in them
# changed in the last 60 minutes. Never touched: unmerged or detached worktrees, the main checkout and its own
# DerivedData, and anything outside ~/Library/Developer/Kite-DerivedData, build/ and .claude/worktrees/.
# -n prints what would be removed and removes nothing. Every removal is appended to build/logs/clean-merged.log.
# One run at a time (build/clean-merged.lock); a second run while one is going exits 0 at once.
# Exit status: 0; 1 outside a git repository; 2 on bad usage.
set -uo pipefail

usage() {
    echo "usage: scripts/clean-merged.sh [-n] [--into <branch>]" >&2
    exit 2
}

dry=0
into=main
while [ "$#" -gt 0 ]; do
    case "$1" in
        -n) dry=1 ;;
        --into)
            [ "$#" -ge 2 ] && [ -n "$2" ] || usage
            shift
            into=$1
            ;;
        *) usage ;;
    esac
    shift
done

common=$(cd "$(git rev-parse --git-common-dir 2> /dev/null)" 2> /dev/null && pwd -P) || {
    echo "clean-merged: not in a git repository" >&2
    exit 1
}
repo=$(dirname "$common")
build="$repo/build"
worktrees="$repo/.claude/worktrees"
dd_root="${HOME:?HOME is not set}/Library/Developer/Kite-DerivedData"
log="$build/logs/clean-merged.log"
lock="$build/clean-merged.lock"
fresh_minutes=60
here=""
top=$(git rev-parse --show-toplevel 2> /dev/null) && here=$(cd "$top" && pwd -P)

note() { # <message>: printed, and logged unless this is a dry run
    echo "$1"
    [ "$dry" -eq 1 ] || printf '%s %s\n' "$(date '+%F %T')" "$1" >> "$log"
}

derived_data_of() { # <physical checkout path>: scripts/derived-data-path.sh's folder, without needing the path to exist
    local hash name
    hash=$(printf '%s' "$1" | shasum -a 1 | cut -c1-8)
    name=$(basename "$1" | LC_ALL=C tr -c 'A-Za-z0-9._\n-' '-')
    printf '%s/%s-%s\n' "$dd_root" "$name" "$hash"
}

remove_tree() { # <path>: rm -rf, only under Kite-DerivedData or build/gate-local
    case "$1" in
        "$dd_root"/?* | "$build"/gate-local/?*) ;;
        *)
            echo "clean-merged: refusing to remove $1 (outside the cleaned folders)" >&2
            return 1
            ;;
    esac
    [ -e "$1" ] || return 0
    if [ "$dry" -eq 1 ]; then echo "would remove $1"; return 0; fi
    rm -rf "${1:?}" && note "removed $1"
}

recent_file() { # <dir> [prune names...]: prints a file changed in the last $fresh_minutes minutes, if any
    local dir=$1 prune=() n
    shift
    for n in "$@"; do prune+=(-name "$n" -o); done
    if [ "${#prune[@]}" -gt 0 ]; then
        unset 'prune[${#prune[@]}-1]'
        find "$dir" \( "${prune[@]}" \) -prune -o -type f -mmin "-$fresh_minutes" -print -quit 2> /dev/null
    else
        find "$dir" -type f -mmin "-$fresh_minutes" -print -quit 2> /dev/null
    fi
}

gate_running() { # <sha>: a live heavy-slot owner or process names it, or its worktree or DerivedData is fresh
    local sha=$1 slot owner pid
    for slot in "$build"/heavy.lock*; do
        owner=$(cat "$slot/owner" 2> /dev/null) || continue
        case "$owner" in "gate-local ${sha:0:12} pid "*) ;; *) continue ;; esac
        pid=$(printf '%s\n' "$owner" | awk '{print $4}')
        [ -n "$pid" ] && kill -0 "$pid" 2> /dev/null && return 0
    done
    local processes # read first, so this script's own grep is not in the list
    processes=$(ps -axo command=)
    grep -qF "${sha:0:12}" <<< "$processes" && return 0
    [ -d "$build/gate-local/$sha" ] && [ -n "$(recent_file "$build/gate-local/$sha")" ] && return 0
    [ -n "$(recent_file "$(derived_data_of "$build/gate-local/$sha")")" ] && return 0
    return 1
}

worktree_differs() { # <worktree>: prints each changed or untracked file (outside build/) that is not as in $into
    local w=$1 entry status file
    while IFS= read -r -d '' entry; do
        status=${entry:0:2}
        file=${entry:3}
        case "$status" in *R* | *C*) IFS= read -r -d '' _ ;; esac
        case "$file" in build/*) continue ;; esac
        git show "$into:$file" 2> /dev/null | cmp -s - "$w/$file" || printf '%s\n' "$file"
    done < <(git -C "$w" status --porcelain=v1 -z -uall 2> /dev/null)
}

clean_worktree() { # <physical worktree path>
    local w=$1 id branch differs dd file
    id=$(basename "$w")
    if [ "$w" = "$here" ]; then echo "keep $id: this script runs in it"; return; fi
    branch=$(git -C "$w" branch --show-current 2> /dev/null)
    if [ -z "$branch" ]; then echo "keep $id: detached or unreadable"; return; fi
    if ! git merge-base --is-ancestor "$branch" "$into" 2> /dev/null; then echo "keep $id: $branch not in $into"; return; fi
    if [ -n "$(recent_file "$w" build .build .git)" ]; then
        echo "keep $id: changed in the last $fresh_minutes min (an agent may be running)"
        return
    fi
    differs=$(worktree_differs "$w")
    if [ -n "$differs" ]; then
        while IFS= read -r file; do echo "  $id: $file differs from $into"; done <<< "$differs"
        echo "keep $id: $(printf '%s\n' "$differs" | wc -l | tr -d ' ') file(s) not in $into"
        return
    fi
    dd=$(derived_data_of "$w")
    if [ "$dry" -eq 1 ]; then
        echo "would remove $id ($branch)"
        [ ! -d "$dd" ] || echo "would remove $dd"
        return
    fi
    git worktree unlock "$w" 2> /dev/null
    if git worktree remove --force "$w" && git branch -D "$branch" > /dev/null; then
        note "removed worktree $id ($branch)"
        remove_tree "$dd"
    else
        echo "clean-merged: could not remove $id ($branch)" >&2
    fi
}

clean_worktrees() {
    local w
    while IFS= read -r w; do
        w=$(cd "$w" 2> /dev/null && pwd -P) || continue
        case "$w" in "$worktrees"/?*) clean_worktree "$w" ;; esac
    done < <(git worktree list --porcelain | sed -n 's/^worktree //p')
}

clean_orphan_derived_data() { # DerivedData of .claude/worktrees/<name> folders that are gone
    local dd name
    for dd in "$dd_root"/*; do
        [ -d "$dd" ] || continue
        name=$(basename "$dd")
        name=${name%-*}
        [ ! -e "$worktrees/$name" ] || continue
        [ "$(derived_data_of "$worktrees/$name")" = "$dd" ] || continue
        if [ -n "$(recent_file "$dd")" ]; then echo "keep $dd: changed in the last $fresh_minutes min"; continue; fi
        remove_tree "$dd"
    done
}

clean_gate_leftovers() { # build/gate-local/<sha> of gates that are not running
    local w sha
    for w in "$build"/gate-local/*; do
        [ -d "$w" ] || continue
        sha=$(basename "$w")
        [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || continue
        if gate_running "$sha"; then echo "keep gate ${sha:0:12}: running"; continue; fi
        if [ "$dry" -eq 1 ]; then echo "would remove $w"; continue; fi
        git worktree remove --force "$w" 2> /dev/null && note "removed $w"
        remove_tree "$w"
    done
    [ "$dry" -eq 1 ] || git worktree prune
}

clean_gate_derived_data() { # <sha>-<hash> of gates whose commit is in $into and that are not running
    local dd sha
    for dd in "$dd_root"/*; do
        [ -d "$dd" ] || continue
        sha=$(basename "$dd")
        sha=${sha%-*}
        [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || continue
        [ "$(derived_data_of "$build/gate-local/$sha")" = "$dd" ] || continue
        if ! git merge-base --is-ancestor "$sha" "$into" 2> /dev/null; then echo "keep gate ${sha:0:12}: not in $into"; continue; fi
        if gate_running "$sha"; then echo "keep gate ${sha:0:12}: running"; continue; fi
        remove_tree "$dd"
    done
}

take_lock() {
    mkdir -p "$build/logs" || exit 1
    if ! mkdir "$lock" 2> /dev/null; then
        local pid
        pid=$(cat "$lock/pid" 2> /dev/null)
        if [ -n "$pid" ] && kill -0 "$pid" 2> /dev/null; then
            echo "clean-merged: another run (pid $pid) is going; nothing to do"
            exit 0
        fi
        rm -rf "${lock:?}" && mkdir "$lock" || exit 1
    fi
    echo "$$" > "$lock/pid"
    trap 'rm -rf "${lock:?}"' EXIT
}

git rev-parse --verify --quiet "$into^{commit}" > /dev/null || {
    echo "clean-merged: '$into' is not a commit" >&2
    exit 2
}
take_lock
cd "$repo" || exit 1
clean_worktrees
[ "$dry" -eq 1 ] || git worktree prune
clean_orphan_derived_data
clean_gate_leftovers
clean_gate_derived_data
df -h "$HOME" | tail -1
exit 0
