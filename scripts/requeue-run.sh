#!/bin/bash
# requeue-run.sh [--dry-run] <run id>: puts a gate or live-pointer run that never got a runner back in the queue, for
# .github/workflows/requeue.yml (ADR 2026-12-10-gate-job-green-when-it-ran).
# GitHub ends a job that waited ~15 minutes for a hosted macOS runner as failed, with the annotation "The job was not
# acquired by Runner of type hosted even after multiple attempts" (runs 48345672752, 48350865474); no workflow setting
# makes it wait longer (timeout-minutes limits running, not queueing). So: when the run concluded failure, a failed job
# (GitHub marks that job cancelled, the run failure) carries that annotation and the run is below REQUEUE_MAX_ATTEMPTS
# (default 5) attempts, re-run it (`gh run rerun`; gate and live-pointer have one job each): the run goes back to the
# queue under the same id. Any other failure, and a run a person cancelled (conclusion cancelled), is left alone.
# Needs gh with GH_REPO and GH_TOKEN (actions: write, checks: read). --dry-run prints the decision only.
# Prints "requeue: rerun ..." or "requeue: leave ...". Exit: 0 decided (rerun done or left), 1 gh failed, 64 usage.
set -uo pipefail

readonly not_acquired='was not acquired by Runner'
readonly max_attempts=${REQUEUE_MAX_ATTEMPTS:-5}
dry_run=0
[ "${1:-}" = --dry-run ] && { dry_run=1; shift; }
[ "$#" -eq 1 ] && [[ $1 =~ ^[0-9]+$ ]] || { echo "usage: scripts/requeue-run.sh [--dry-run] <run id>" >&2; exit 64; }
run=$1
repo=${GH_REPO:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)} || exit 1

state=$(gh api "repos/$repo/actions/runs/$run" --jq '"\(.conclusion // "") \(.run_attempt) \(.name)"') \
    || { echo "requeue: cannot read run $run" >&2; exit 1; }
read -r conclusion attempt name <<< "$state"
if [ "$conclusion" != failure ]; then
    echo "requeue: leave $name run $run: conclusion ${conclusion:-none}, not failure"
    exit 0
fi
jobs=$(gh api "repos/$repo/actions/runs/$run/attempts/$attempt/jobs" \
    --jq '.jobs[] | select(.conclusion == "failure" or .conclusion == "cancelled") | .id') \
    || { echo "requeue: cannot list the jobs of run $run" >&2; exit 1; }
waiting=0
for job in $jobs; do
    messages=$(gh api "repos/$repo/check-runs/$job/annotations" --jq '.[].message') \
        || { echo "requeue: cannot read the annotations of job $job" >&2; exit 1; }
    if grep -qF "$not_acquired" <<< "$messages"; then waiting=$((waiting + 1)); fi
done
if [ "$waiting" -eq 0 ]; then
    echo "requeue: leave $name run $run: it failed, but not for want of a runner"
    exit 0
fi
if [ "$attempt" -ge "$max_attempts" ]; then
    echo "requeue: leave $name run $run: no runner after $attempt attempts (limit $max_attempts)"
    echo "::warning::requeue: $name run $run got no hosted runner in $attempt attempts; dispatch it again later"
    exit 0
fi
echo "requeue: rerun $name run $run: $waiting job(s) got no runner, attempt $attempt of $max_attempts"
[ "$dry_run" -eq 1 ] && exit 0
gh run rerun "$run" --repo "$repo" || { echo "requeue: gh run rerun $run failed" >&2; exit 1; }
