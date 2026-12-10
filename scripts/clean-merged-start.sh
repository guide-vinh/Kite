#!/bin/sh
# Starts scripts/clean-merged.sh detached (ADR 2026-12-10-clean-up-after-every-merge), for the post-merge and pre-push
# hooks: only in the main checkout (not a worktree), only while it is on main, only unless kite.cleanHook is false.
# The run gets its own session and process group (a relaunch or a closed terminal does not stop it) and appends to
# <main checkout>/build/logs/clean-merged-hook.log. Returns at once and always exits 0, so a hook never blocks or fails.
#   scripts/clean-merged-start.sh <hook name>

hook=${1:-hook}
[ "$(git config --bool kite.cleanHook 2> /dev/null)" != false ] || exit 0
git_dir=$(cd "$(git rev-parse --git-dir 2> /dev/null)" 2> /dev/null && pwd -P) || exit 0
common=$(cd "$(git rev-parse --git-common-dir 2> /dev/null)" 2> /dev/null && pwd -P) || exit 0
[ "$git_dir" = "$common" ] || exit 0 # a linked worktree
[ "$(git branch --show-current 2> /dev/null)" = main ] || exit 0
repo=$(dirname "$common")
script="$repo/scripts/clean-merged.sh"
[ -x "$script" ] || exit 0
mkdir -p "$repo/build/logs" 2> /dev/null || exit 0
log="$repo/build/logs/clean-merged-hook.log"
echo "$(date '+%F %T') $hook: starting scripts/clean-merged.sh" >> "$log" 2> /dev/null || exit 0
(
    cd "$repo" || exit 0
    nohup python3 -I -c 'import os, sys; os.setsid(); os.execvp(sys.argv[1], sys.argv[1:])' "$script" \
        < /dev/null >> "$log" 2>&1 &
) > /dev/null 2>&1
exit 0
