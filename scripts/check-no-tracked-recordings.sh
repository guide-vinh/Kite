#!/bin/bash
# Recordings gate (brief T16 A1, DECISIONS Q8): live terminal recordings stay on the user's machine, never in git.
# Fails when
#   - any file under recordings/ is tracked (or staged), or
#   - a *.termrec file is tracked outside Packages/TerminalKit/Tests/TerminalKitTests/Fixtures/sessions/, or
#   - a tracked *.termrec file's first line is not exactly `KITE-TERMREC 1` (version 2 is the live recorder's format).
# Usage: scripts/check-no-tracked-recordings.sh [--staged]
#   (no option) checks every tracked file (working-tree content; the index blob when the file is deleted on disk);
#   --staged    checks the files added, copied, modified or renamed in the index (their staged blobs), for the
#               pre-commit hook.
# Prints only file names, never file contents. Exit status: 0 clean, 1 on any hit, 2 on a usage error.

set -u

readonly RECORDINGS_DIR="recordings/"
readonly FIXTURE_DIR="Packages/TerminalKit/Tests/TerminalKitTests/Fixtures/sessions/"
readonly ALLOWED_FIRST_LINE="KITE-TERMREC 1"

staged=0
case "${1:-}" in
    "") ;;
    --staged) staged=1 ;;
    *)
        echo "usage: $0 [--staged]" >&2
        exit 2
        ;;
esac

cd "$(git rev-parse --show-toplevel)" || exit 2

# The first line of a tracked file: the staged blob with --staged, else the working-tree file (index blob if gone).
first_line() {
    if [ "$staged" -eq 0 ] && [ -f "$1" ]; then
        head -n 1 "$1"
    else
        git cat-file blob ":$1" 2>/dev/null | head -n 1
    fi
}

list_files() {
    if [ "$staged" -eq 1 ]; then
        git diff --cached --name-only -z --diff-filter=ACMR
    else
        git ls-files -z
    fi
}

hits=""
while IFS= read -r -d '' path; do
    case "$path" in
        "$RECORDINGS_DIR"*)
            hits+="  $path: files under recordings/ must never be committed"$'\n'
            continue
            ;;
    esac
    case "$path" in
        *.termrec) ;;
        *) continue ;;
    esac
    case "$path" in
        "$FIXTURE_DIR"*) ;;
        *)
            hits+="  $path: .termrec files may only live in $FIXTURE_DIR"$'\n'
            continue
            ;;
    esac
    if [ "$(first_line "$path")" != "$ALLOWED_FIRST_LINE" ]; then
        hits+="  $path: first line is not '$ALLOWED_FIRST_LINE' (live version-2 recordings are never committed)"$'\n'
    fi
done < <(list_files)

if [ -n "$hits" ]; then
    echo "check-no-tracked-recordings: recordings must stay local (brief T16, DECISIONS Q8):" >&2
    printf '%s' "$hits" >&2
    echo "  Unstage them (git rm --cached <file>); live recordings belong in the ignored recordings/ folder." >&2
    exit 1
fi
exit 0
