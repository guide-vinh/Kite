#!/bin/bash
# Pre-check of `make scrub-claude` and `make replay-claude` (brief T16 B4): fails loudly, before anything is built,
# when the recordings folder or its subfolder is missing or holds no *.termrec file, and refuses a recordings folder
# inside this repository that git does not ignore (the reports contain screen text). On success prints the absolute
# recordings folder (for KITE_CLAUDE_RECORDINGS) and nothing else on stdout.
# Prints folder names only, never file contents.
# Usage: scripts/check-claude-recordings.sh <target> <recordings folder> <subfolder> <next step>
# Exit status: 0 ready, 1 not ready, 2 usage error.

set -u

readonly PROCEDURE="docs/slp/T16-recording-procedure.md"

[ "$#" -eq 4 ] || {
    echo "usage: $0 <target> <recordings folder> <subfolder> <next step>" >&2
    exit 2
}
target=$1
folder=$2
subfolder=$3
next_step=$4

fail() {
    echo "$target: $1" >&2
    echo "$target: $next_step (see $PROCEDURE)" >&2
    exit 1
}

[ -d "$folder/$subfolder" ] || fail "no folder $folder/$subfolder: there are no recordings to work on"
shopt -s nullglob
recordings=("$folder/$subfolder"/*.termrec)
[ "${#recordings[@]}" -gt 0 ] || fail "no .termrec file in $folder/$subfolder"

absolute=$(cd "$folder" && pwd -P) || fail "cannot enter $folder"
repository=$(cd "$(git rev-parse --show-toplevel)" && pwd -P) || exit 2
case "$absolute/" in
    "$repository"/*)
        git check-ignore -q "$absolute/$subfolder" \
            || fail "$folder is inside the repository but not ignored by git; refusing to write reports there"
        ;;
esac
echo "$absolute"
