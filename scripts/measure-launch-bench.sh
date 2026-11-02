#!/bin/bash
# Cold launch of the bench variant (`make perf-launch-release`): runs scripts/measure-launch.sh (unchanged: same runs,
# budget and output) on the bench app in place, after checking that its bundle id is the bench one, and removes its
# preferences and saved state before and after (scripts/remove-bench-state.sh). No copy, no re-signing.
#
# Usage: scripts/measure-launch-bench.sh <path to the bench Kite.app>
set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
app="${1:?usage: $0 <path to the bench Kite.app>}"

cleanup() {
    "$script_dir/remove-bench-state.sh" "$app" || echo "measure-launch-bench: cleanup failed" >&2
}
# Also refuses a non-bench app, before anything is launched.
"$script_dir/remove-bench-state.sh" "$app"
trap cleanup EXIT

echo "bench app: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")"
"$script_dir/measure-launch.sh" "$app"
