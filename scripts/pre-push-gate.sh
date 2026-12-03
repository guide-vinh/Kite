#!/bin/bash
# Pre-push guard (ADR 2026-12-03-the-gate-runs-locally): refuses a push that updates refs/heads/main to a commit
# without a passing local gate record (<build>/gate-results/<sha>.txt with "exit: 0", written by
# scripts/gate-local.sh). Every other ref (gate/*, feature branches, tags) and a deletion pass through.
# Runs as git's pre-push hook: stdin holds "<local ref> <local sha> <remote ref> <remote sha>" lines.
# Enabled by `make install-gate-hook` (git config kite.gateHook true; scripts/git-hooks/pre-push calls this script),
# never automatically. Bypass for one push with git's own `git push --no-verify`.
# Overridable for tests: KITE_GATE_BUILD_DIR (<build>; default the main checkout's build folder).
# Exit status: 0 to allow the push, 1 to refuse it.
set -uo pipefail

common=$(cd "$(git rev-parse --git-common-dir)" && pwd -P) || exit 1
results="${KITE_GATE_BUILD_DIR:-$(dirname "$common")/build}/gate-results"
zero_sha=0000000000000000000000000000000000000000
refused=0

while read -r local_ref local_sha remote_ref _; do
    [ "$remote_ref" = refs/heads/main ] || continue
    [ "$local_sha" != "$zero_sha" ] || continue
    record="$results/$local_sha.txt"
    if [ -f "$record" ] && grep -qxF "sha: $local_sha" "$record" && grep -qxF "exit: 0" "$record"; then
        echo "pre-push-gate: $local_sha passed the local gate ($record)"
        continue
    fi
    echo "pre-push-gate: refusing to push $local_ref ($local_sha) to main: no passing gate record at $record" >&2
    echo "pre-push-gate: run scripts/gate-local.sh $local_sha first (bypass: git push --no-verify)" >&2
    refused=1
done
exit "$refused"
