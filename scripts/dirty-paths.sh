#!/bin/bash
# Usage: scripts/dirty-paths.sh <repo root>
# Prints the `git status --porcelain` lines of changes that block a release: everything except paths under
# docs/design/ (design files are not build inputs). Used by dist.sh and release.sh, so both apply one rule.
# Exit status: 0 (also when nothing is printed), 1 if git status fails, 2 on bad arguments.
set -u
readonly DESIGN_DIR=docs/design/
[ $# -eq 1 ] || { echo "usage: $0 <repo root>" >&2; exit 2; }
status=$(git -C "$1" status --porcelain --untracked-files=all) || exit 1
while IFS= read -r line; do
    [ -n "$line" ] || continue
    case "${line:3}" in "$DESIGN_DIR"*) ;; *) printf '%s\n' "$line" ;; esac
done <<< "$status"
exit 0
