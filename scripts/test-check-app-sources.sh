#!/bin/bash
# Self-test of scripts/check-app-sources.py (ADR 2026-11-30 test-host-outside-documents): the real tree passes; a copy
# of App/ and the Packages/ catalogs passes; each sabotaged copy fails with its guard's message; too small a tree fails
# the "must really read" checks; a missing folder exits 2. Part of `make test`.

set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root="$script_dir/.."
check="$script_dir/check-app-sources.py"
work=$(mktemp -d "${TMPDIR:-/tmp}/check-app-sources.XXXXXX")
trap 'rm -rf "$work"' EXIT
failures=0

fail() { echo "FAIL $1"; failures=$((failures + 1)); }

# A fresh copy of App/ and of every catalog under Packages/ (outside .build/) at <dir>.
copy_tree() { # <dir>
    mkdir -p "$1/Packages"
    cp -Rc "$root/App" "$1/App" 2> /dev/null || cp -R "$root/App" "$1/App"
    (cd "$root" && find Packages -name '*.xcstrings' -not -path '*/.build/*' -print0) \
        | while IFS= read -r -d '' catalog; do
            mkdir -p "$1/$(dirname "$catalog")"
            cp "$root/$catalog" "$1/$catalog"
        done
}

# Runs the check on <dir> and expects <status> and, when given, an output line containing <text>.
expect() { # <name> <dir> <status> [<text>]
    local output status
    output=$(python3 -I "$check" "$2" 2>&1)
    status=$?
    [ "$status" -eq "$3" ] || { fail "$1: exit $status, expected $3"; printf '%s\n' "$output" | head -5; return; }
    if [ -n "${4:-}" ] && ! grep -qF -- "$4" <<< "$output"; then
        fail "$1: no line with '$4'"
        printf '%s\n' "$output" | head -5
    fi
}

# Copies the tree to <name>, appends <line> to an App/ Swift source and expects a failure naming <text>.
sabotage_source() { # <name> <line> <text>
    local dir="$work/$1" file
    copy_tree "$dir"
    file=$(find "$dir/App" -name '*.swift' | LC_ALL=C sort | head -1)
    printf '\n%s\n' "$2" >> "$file"
    expect "$1" "$dir" 1 "$3: $(basename "$file") contains"
}

expect "real tree" "$root" 0 "check-app-sources: ok"
copy_tree "$work/copy"
expect "unchanged copy" "$work/copy" 0 "check-app-sources: ok"

sabotage_source cursor-pop 'func f() { NSCursor.pop() }' CursorStackGuard
sabotage_source cursor-push 'func f() { NSCursor.pointingHand.push() }' CursorStackGuard
sabotage_source destructive-delete 'func f() { service.deleteUntrackedFilesDestructively() }' GitChangesGuard
sabotage_source git-clean 'let arguments = ["clean", "-fd"]' GitChangesGuard

# A Vietnamese value that says "Folder" in an App catalog.
dir="$work/wording"
copy_tree "$dir"
catalog=$(find "$dir/App" -name '*.xcstrings' | LC_ALL=C sort | head -1)
python3 -I - "$catalog" << 'EOF'
import json, sys
path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    data = json.load(handle)
data["strings"]["sabotage key"] = {"localizations": {"vi": {"variations": {"plural": {
    "other": {"stringUnit": {"state": "translated", "value": "Mở Folder"}}}}}}}
with open(path, "w", encoding="utf-8") as handle:
    json.dump(data, handle, ensure_ascii=False)
EOF
expect "vietnamese folder" "$dir" 1 "VietnameseWording: $(basename "$catalog") sabotage key: Mở Folder"

# Too little to read: a nearly empty App/ and no catalogs.
mkdir -p "$work/small/App" "$work/small/Packages"
printf 'let a = 1\n' > "$work/small/App/A.swift"
expect "few sources (cursor)" "$work/small" 1 "CursorStackGuard: the guard must really read the sources"
expect "few sources (git)" "$work/small" 1 "GitChangesGuard: the guard must really read the sources"
expect "no catalogs" "$work/small" 1 "VietnameseWording: the guard must really read the catalogs"
expect "no values" "$work/small" 1 "VietnameseWording: the guard must really read Vietnamese values"

# Catalogs under .build/ are not read.
dir="$work/build-catalog"
copy_tree "$dir"
mkdir -p "$dir/Packages/CoreKit/.build/x"
printf '{"strings":{"k":{"localizations":{"vi":{"stringUnit":{"value":"folder"}}}}}}' \
    > "$dir/Packages/CoreKit/.build/x/Built.xcstrings"
expect ".build catalog ignored" "$dir" 0 "check-app-sources: ok"

mkdir -p "$work/missing/App"
expect "missing Packages" "$work/missing" 2

if [ "$failures" -gt 0 ]; then
    echo "test-check-app-sources: $failures failure(s)"
    exit 1
fi
echo "test-check-app-sources: ok"
