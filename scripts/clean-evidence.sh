#!/bin/bash
# Deletes the screenshots and downloaded runs of finished work (ADR 2026-12-25-evidence-of-finished-work-is-deleted),
# run by scripts/git-hooks/pre-push for a push of main (so right after a release), or by hand:
#   scripts/clean-evidence.sh [-n]
# In the main checkout (the parent of `git rev-parse --git-common-dir`) it looks at each folder
#   docs/slp/handoff/work/<task> and build/evidence/<task>: its images (png, jpg, jpeg, heic) are deleted; the reports
#      and logs stay;
#   build/hosted/<run>: deleted whole (a copy of a run on GitHub).
# Work is finished when nothing in its folder changed since the latest release (the newest v* tag). Kept in any case:
# a folder that holds a file named KEEP, one with the name of a local branch (unmerged work: merged branches are
# deleted by scripts/clean-merged.sh), build/evidence/site (the website's images), build/evidence/kept-worktrees, and
# files that git tracks. Links are never followed. No v* tag: nothing is deleted.
# -n prints what would be deleted and deletes nothing. Deletions are appended to build/logs/clean-evidence.log.
# Off for one repository: git config kite.evidenceHook false.
# Exit status: 0; 1 when something could not be deleted; 2 outside a git repository or on bad usage.
set -uo pipefail

dry=0
case "$#:${1:-}" in
    0:) ;;
    1:-n) dry=1 ;;
    *)
        echo "usage: scripts/clean-evidence.sh [-n]" >&2
        exit 2
        ;;
esac
[ "$(git config --bool kite.evidenceHook 2> /dev/null)" != false ] || exit 0
common=$(cd "$(git rev-parse --git-common-dir 2> /dev/null)" 2> /dev/null && pwd -P) || {
    echo "clean-evidence: not in a git repository" >&2
    exit 2
}
cd "$(dirname "$common")" || exit 2
released=$(git for-each-ref --sort=-creatordate --count=1 --format='%(creatordate:unix)' 'refs/tags/v*')
[ -n "$released" ] || exit 0

status=0
images=(\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.heic' \))

finished() { # <folder>: nothing in it changed since the latest release, and nothing says to keep it
    local newest
    case "$1" in build/evidence/site | build/evidence/kept-worktrees) return 1 ;; esac
    [ -d "$1" ] && [ ! -L "$1" ] && [ ! -e "$1/KEEP" ] || return 1
    ! git show-ref --verify --quiet "refs/heads/$(basename "$1")" || return 1
    [ -z "$(git ls-files -- "$1" | head -n 1)" ] || return 1
    newest=$(find "$1" -type f -exec stat -f '%m' {} + | sort -rn | head -n 1)
    [ -n "$newest" ] && [ "$newest" -lt "$released" ]
}

note() { # <message>
    echo "clean-evidence: $1"
    [ "$dry" -eq 1 ] || { mkdir -p build/logs && echo "$(date '+%F %T') $1" >> build/logs/clean-evidence.log; }
}

for folder in docs/slp/handoff/work/* build/evidence/*; do
    finished "$folder" || continue
    count=$(find "$folder" -type f "${images[@]}" -print | wc -l | tr -d ' ')
    [ "$count" -gt 0 ] || continue
    if [ "$dry" -eq 1 ] || find "$folder" -type f "${images[@]}" -delete; then
        note "$folder: $count images"
    else
        status=1
    fi
done
for folder in build/hosted/*; do
    finished "$folder" || continue
    if [ "$dry" -eq 1 ] || rm -rf "${folder:?}"; then
        note "$folder"
    else
        status=1
    fi
done
exit "$status"
