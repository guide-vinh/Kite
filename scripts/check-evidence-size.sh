#!/bin/bash
# Warns when the evidence that live checks leave on this Mac (screenshots, downloaded runs) takes too much disk space
# (ADR 2026-12-25-evidence-of-finished-work-is-deleted). Run by scripts/git-hooks/post-merge and, for a push of
# main, scripts/git-hooks/pre-push; or by hand:
#   scripts/check-evidence-size.sh
# Measures, in the main checkout (the parent of `git rev-parse --git-common-dir`): the images (png, jpg, jpeg, heic)
# under docs/slp/handoff/work and build/evidence (but build/evidence/site, the website's), and every file under
# build/hosted. Over the limit it prints the total and the largest folders on stderr. It only reads;
# scripts/clean-evidence.sh deletes.
# Limit in MB: git config kite.evidenceLimitMB, default 500. Off for one repository: git config kite.evidenceHook false.
# Exit status: 0 within the limit, or off; 1 over it (the hooks ignore this); 2 outside a git repository or on a bad
# limit.
set -uo pipefail

default_limit_mb=500
shown_folders=8

[ "$(git config --bool kite.evidenceHook 2> /dev/null)" != false ] || exit 0
common=$(cd "$(git rev-parse --git-common-dir 2> /dev/null)" 2> /dev/null && pwd -P) || {
    echo "evidence-size: not in a git repository" >&2
    exit 2
}
limit=$(git config kite.evidenceLimitMB 2> /dev/null) || limit=$default_limit_mb
case "$limit" in
    "" | *[!0-9]*)
        echo "evidence-size: kite.evidenceLimitMB must be a whole number of MB, got '$limit'" >&2
        exit 2
        ;;
esac
cd "$(dirname "$common")" || exit 2

sizes() { # prints "<bytes> <path>" of every evidence file
    local folder
    for folder in docs/slp/handoff/work build/evidence; do
        [ ! -d "$folder" ] || find "$folder" -path build/evidence/site -prune -o -type f \
            \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.heic' \) -exec stat -f '%z %N' {} +
    done
    [ ! -d build/hosted ] || find build/hosted -type f -exec stat -f '%z %N' {} +
}

# One line per task folder: docs/slp/handoff/work/<task>, build/evidence/<task>, build/hosted/<run>; the total first.
report=$(sizes | awk '
    {
        size = $1
        sub(/^[0-9]+ /, "")
        count = split($0, part, "/")
        depth = part[1] == "docs" ? 5 : 3
        if (depth >= count) depth = count - 1
        folder = part[1]
        for (i = 2; i <= depth; i++) folder = folder "/" part[i]
        bytes[folder] += size
        total += size
    }
    END {
        printf "%d total\n", total / 1048576
        for (folder in bytes) printf "%d %s\n", bytes[folder] / 1048576, folder
    }' | sort -k1,1nr -k2)
total=$(printf '%s\n' "$report" | awk '$2 == "total" { print $1; exit }')
[ "$total" -gt "$limit" ] || exit 0

{
    echo "evidence-size: WARNING: screenshots and downloaded runs take $total MB, the limit is $limit MB. Largest:"
    printf '%s\n' "$report" | awk -v shown="$shown_folders" '$2 != "total" && n < shown {
        size = $1; sub(/^[0-9]+ /, ""); printf "  %6d MB  %s\n", size, $0; n++ }'
    echo "evidence-size: scripts/clean-evidence.sh -n lists what finished work left; delete the images of merged tasks."
} >&2
exit 1
