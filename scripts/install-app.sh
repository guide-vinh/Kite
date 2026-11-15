#!/bin/bash
# Installs a built app bundle into a folder (`make install`: build/release/Kite.app into $KITE_INSTALL_DIR, default
# ~/Applications). Creates the folder if missing. Refuses (exit 1, nothing changed) when the source app is missing or
# not validly signed, or while any process runs an executable of the installed copy (<dest>/<App>.app/Contents/MacOS/*).
# Otherwise copies with ditto (keeps the signature) to a temporary name in the destination folder, verifies that copy
# with `codesign --verify --deep --strict`, then swaps it in place of the older copy; on any failure the older copy
# stays as it was and no half-copied app is left behind. Prints the installed path.
#
# Usage: scripts/install-app.sh <path/to/App.app> <destination folder>
set -u

if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
    echo "usage: $0 <path/to/App.app> <destination folder>" >&2
    exit 2
fi
source_app=$1
dest_dir=$2
name=$(basename "$source_app")

fail() { echo "install: $1" >&2; exit 1; }

[ -d "$source_app/Contents/MacOS" ] || fail "no app at $source_app; run make release-build first"
codesign --verify --deep --strict "$source_app" 2>/dev/null || fail "$source_app is not validly signed; run make release-build again"
mkdir -p "$dest_dir" || fail "cannot create $dest_dir"
dest_dir=$(cd "$dest_dir" && pwd -P) || fail "cannot open $dest_dir"
target="$dest_dir/$name"

# PIDs of processes that run (have open) an executable of the installed copy. lsof matches the file itself, so a
# process started through a symlink or a relative path is found too.
running_pids() {
    [ -d "$target/Contents/MacOS" ] || return 0
    local exe
    for exe in "$target"/Contents/MacOS/*; do
        [ -f "$exe" ] && lsof -t -- "$exe" 2>/dev/null
    done | sort -u
}

refuse_if_running() {
    local pids
    pids=$(running_pids)
    [ -z "$pids" ] || fail "$target is running (PID $(echo "$pids" | tr '\n' ' ' | sed 's/ $//')); quit it and run make install again"
}

refuse_if_running

staging="$dest_dir/.$name.installing.$$"
previous="$dest_dir/.$name.previous.$$"
cleanup() { rm -rf "$staging"; }
trap cleanup EXIT

ditto "$source_app" "$staging" || fail "copy to $dest_dir failed; the installed copy is unchanged"
codesign --verify --deep --strict "$staging" 2>/dev/null || fail "the copied app does not verify; the installed copy is unchanged"
# Checked again right before the swap: the copy may take a while.
refuse_if_running

if [ -e "$target" ]; then
    mv "$target" "$previous" || fail "cannot move the older copy aside; it is unchanged"
fi
if ! mv "$staging" "$target"; then
    [ -e "$previous" ] && mv "$previous" "$target"
    fail "cannot move the new copy into place; the older copy is restored"
fi
rm -rf "$previous" || echo "install: could not remove the older copy at $previous" >&2

codesign --verify --deep --strict --verbose=2 "$target" || fail "the installed app does not verify: $target"
echo "install: installed $target"
