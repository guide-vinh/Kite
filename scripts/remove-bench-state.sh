#!/bin/bash
# Removes the preferences domain, the preferences file and the saved application state of the bench variant
# (`make build-bench`: bundle id renamed at build time). Refuses any app whose bundle id does not end in the bench
# suffix, so the user's own Kite preferences can never be deleted by mistake. The app bundle itself is kept (it is a
# build product under build/, removed by `make clean`).
#
# Usage: scripts/remove-bench-state.sh <path to the bench Kite.app>
# Run it only after the bench process has exited (the caller terminates the PID it started).
set -euo pipefail

readonly BENCH_ID_SUFFIX=".bench"

app="${1:?usage: $0 <path to the bench Kite.app>}"
plist="$app/Contents/Info.plist"
[[ -f "$plist" ]] || { echo "remove-bench-state: $plist not found" >&2; exit 1; }
bench_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")"
[[ "$bench_id" == *"$BENCH_ID_SUFFIX" ]] || {
    echo "remove-bench-state: $bench_id is not the bench variant; nothing removed" >&2
    exit 1
}

# `defaults delete` fails when the domain does not exist (the app never wrote a preference): not an error here.
defaults delete "$bench_id" > /dev/null 2>&1 || true
rm -f "$HOME/Library/Preferences/$bench_id.plist"
rm -rf "$HOME/Library/Saved Application State/$bench_id.savedState"
