#!/bin/bash
# Pre-push guard (ADR 2026-12-03-the-gate-runs-locally): refuses a push that updates refs/heads/main to a commit
# without a passing local gate record (<build>/gate-results/<sha>.txt with "exit: 0", written by
# scripts/gate-local.sh). The record is found by scripts/gate-record.sh, the rule `make release` uses (ADR
# 2026-12-03-release-checks-gate-package-smoke-and-feed-probe): the commit's own record, or an ancestor's when only
# project.yml's MARKETING_VERSION / CURRENT_PROJECT_VERSION lines changed since (a release commit of dist.sh).
# Every other ref (gate/*, feature branches, tags) and a deletion pass through.
# Runs as git's pre-push hook: stdin holds "<local ref> <local sha> <remote ref> <remote sha>" lines.
# Enabled by `make install-gate-hook` (git config kite.gateHook true; scripts/git-hooks/pre-push calls this script),
# never automatically. Bypass for one push with git's own `git push --no-verify`.
# Overridable for tests: KITE_GATE_BUILD_DIR (<build>; default the main checkout's build folder).
# Exit status: 0 to allow the push, 1 to refuse it.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=$(git rev-parse --show-toplevel) || exit 1
zero_sha=0000000000000000000000000000000000000000
refused=0

while read -r local_ref local_sha remote_ref _; do
    [ "$remote_ref" = refs/heads/main ] || continue
    [ "$local_sha" != "$zero_sha" ] || continue
    if found=$("$script_dir/gate-record.sh" "$root" "$local_sha" 2>&1); then
        echo "pre-push-gate: $local_sha passed the local gate ($(head -n 1 <<< "$found"))"
        sed -n '2,$p' <<< "$found"
        continue
    fi
    printf '%s\n' "$found" >&2
    echo "pre-push-gate: refusing to push $local_ref ($local_sha) to main: no passing gate record covers it" >&2
    echo "pre-push-gate: run scripts/gate-local.sh $local_sha first (bypass: git push --no-verify)" >&2
    refused=1
done
exit "$refused"
