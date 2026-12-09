#!/bin/bash
# Remote clean gate (briefs CI1, CI2): runs .github/workflows/gate.yml on a GitHub-hosted runner for HEAD.
#   scripts/gate-remote.sh <task> [<log-dir>]   push HEAD to origin gate/<task> (no force), find the gate run that
#                                               push created (a run of that branch and commit that did not exist
#                                               before the push), wait until it completes, download its gate-log
#                                               artifact into <log-dir> (default build/gate/<task>), print the
#                                               conclusion and, when it is not success, why.
#   scripts/gate-remote.sh --cleanup <task>     delete the remote branch gate/<task>.
# <task> must match ^[a-z0-9][a-z0-9._-]*$ and must not be "main". Never pushes main, never force pushes.
# Exit status: 0 only if that run concluded success and the downloaded gate-summary.txt has a passing BLOCKING line (the
# job is green whenever the gate ran, ADR 2026-12-10-gate-job-green-when-it-ran), or the cleanup worked; 1 for any other conclusion (empty,
# cancelled, timed_out, failure, ...), a run that never appears or never completes, or a failed step; 2 on bad usage.
# gh errors while finding or watching the run are retried up to the limits below and never read as a result.
# Finding the run waits by wall-clock time, not a try count (brief GATEWAIT): GitHub can take minutes to create the run
# when the queue is busy or the API is near its rate limit. A rate-limit answer (HTTP 403/429) waits until the reset
# time from `gh api rate_limit` (capped), or backs off by doubling when that is unreadable. Giving up exits 1 and
# prints the `gh run list` command that finds the run later.
# Overridable for tests: KITE_GATE_REMOTE (default origin), KITE_GATE_FIND_TIMEOUT (seconds to wait for the run to
# appear, default 900) / KITE_GATE_FIND_INTERVAL (seconds between polls, default 20) / KITE_GATE_RATE_WAIT_MAX (longest
# single rate-limit wait, default 300), KITE_GATE_WATCH_TRIES / KITE_GATE_WATCH_INTERVAL (gh run watch / view attempts
# until the run completes; 30 x 30 s rides out about 15 minutes of gh or network errors).
set -uo pipefail

readonly workflow=gate.yml
readonly artifact=gate-log
readonly remote=${KITE_GATE_REMOTE:-origin}
readonly find_timeout=${KITE_GATE_FIND_TIMEOUT:-900}
readonly find_interval=${KITE_GATE_FIND_INTERVAL:-20}
readonly rate_wait_max=${KITE_GATE_RATE_WAIT_MAX:-300}
readonly watch_tries=${KITE_GATE_WATCH_TRIES:-30}
readonly watch_interval=${KITE_GATE_WATCH_INTERVAL:-30}
readonly list_limit=20
readonly name_pattern='^[a-z0-9][a-z0-9._-]*$'

usage() {
    echo "usage: scripts/gate-remote.sh <task> [<log-dir>] | --cleanup <task>" >&2
    exit 2
}

validate_task() { # <task>
    if [[ ! $1 =~ $name_pattern ]]; then
        echo "gate-remote: task name '$1' must match $name_pattern" >&2
        exit 2
    fi
    if [ "$1" = main ]; then
        echo "gate-remote: refusing the task name 'main'" >&2
        exit 2
    fi
}

use_launchd_agent() {
    if [ -z "${SSH_AUTH_SOCK:-}" ]; then
        SSH_AUTH_SOCK=$(launchctl getenv SSH_AUTH_SOCK 2> /dev/null || true)
        export SSH_AUTH_SOCK
    fi
}

list_runs() { # <branch> <sha>: prints that commit's gate run ids on <branch>, newest first, one per line
    gh run list --workflow "$workflow" --branch "$1" --commit "$2" --event push --limit "$list_limit" \
        --json databaseId,createdAt --jq 'sort_by(.createdAt) | reverse | .[].databaseId'
}

now() { date +%s; }

is_rate_limited() { # <gh stderr file>
    grep -qiE 'rate limit|HTTP 403|HTTP 429' "$1"
}

rate_limit_wait() { # <current back-off> <seconds left>: prints how long to wait after a rate-limit answer
    local backoff=$1 left=$2 reset wait
    if reset=$(gh api rate_limit --jq '.resources.core.reset' 2> /dev/null) && [[ $reset =~ ^[0-9]+$ ]]; then
        wait=$((reset - $(now) + 1))
        [ "$wait" -ge "$backoff" ] || wait=$backoff
    else
        wait=$((backoff * 2))
    fi
    [ "$wait" -le "$rate_wait_max" ] || wait=$rate_wait_max
    [ "$wait" -le "$left" ] || wait=$left
    [ "$wait" -ge 0 ] || wait=0
    echo "$wait"
}

new_run_id() { # <ids> <ids before the push>: prints the first id that did not exist before the push
    local id
    for id in $1; do
        # A run that existed before the push (an older, maybe cancelled run of the same commit) is not ours.
        if ! grep -qxF -- "$id" <<< "$2"; then
            echo "$id"
            return 0
        fi
    done
    return 1
}

give_up() { # <branch> <sha>
    echo "gate-remote: no new $workflow run for $2 on $1 after ${find_timeout}s; the push stands, not a pass" >&2
    echo "gate-remote: find it later with: gh run list --workflow $workflow --branch $1 --commit $2 --event push" >&2
    return 1
}

find_run() { # <branch> <sha> <ids before the push>: prints the id of the run the push created
    local branch=$1 sha=$2 before=$3 deadline polls=0 ids wait backoff=$find_interval err
    deadline=$(($(now) + find_timeout))
    err=$(mktemp) || return 1
    while :; do
        polls=$((polls + 1))
        wait=$find_interval
        if ids=$(list_runs "$branch" "$sha" 2> "$err"); then
            backoff=$find_interval
            new_run_id "$ids" "$before" && { rm -f "$err"; return 0; }
        elif is_rate_limited "$err"; then
            wait=$(rate_limit_wait "$backoff" $((deadline - $(now))))
            backoff=$((wait > backoff ? wait : backoff))
            echo "gate-remote: GitHub API rate limit (poll $polls), waiting ${wait}s" >&2
        else
            echo "gate-remote: gh run list failed (poll $polls): $(head -n 1 "$err"), retrying" >&2
        fi
        [ $(($(now) + wait)) -lt "$deadline" ] || break
        sleep "$wait"
    done
    rm -f "$err"
    give_up "$branch" "$sha"
}

wait_run() { # <id>: waits until the run is completed and prints its conclusion (may be empty)
    local id=$1 try state status conclusion
    for ((try = 1; try <= watch_tries; try++)); do
        # Only blocks until the run ends; its exit status is not a result (gh may time out or lose the network).
        gh run watch "$id" > /dev/null 2>&1
        if state=$(gh run view "$id" --json status,conclusion --jq '"\(.status) \(.conclusion // "")"'); then
            read -r status conclusion <<< "$state"
            if [ "$status" = completed ]; then
                echo "$conclusion"
                return 0
            fi
            echo "gate-remote: run $id is $status after gh run watch returned (try $try of $watch_tries)" >&2
        else
            echo "gate-remote: gh run view $id failed (try $try of $watch_tries), retrying" >&2
        fi
        sleep "$watch_interval"
    done
    echo "gate-remote: run $id did not complete within $watch_tries watch tries" >&2
    return 1
}

explain() { # <conclusion>: why a conclusion is not a pass
    case "$1" in
        "") echo "the run completed without a conclusion" ;;
        cancelled) echo "the run was cancelled (by hand, or a newer gate run of the same branch replaced it)" ;;
        timed_out) echo "the run hit the workflow timeout" ;;
        failure) echo "the gate failed; read the log" ;;
        *) echo "the conclusion '$1' is not success" ;;
    esac
}

cleanup() { # <task>
    local branch="gate/$1"
    git push "$remote" --delete "$branch" || { echo "gate-remote: could not delete $remote $branch" >&2; exit 1; }
    echo "gate-remote: deleted $remote $branch"
}

gate() { # <task> <log-dir>
    local branch="gate/$1" dir=$2 sha before id conclusion
    sha=$(git rev-parse --verify HEAD) || exit 1
    before=$(list_runs "$branch" "$sha") || { echo "gate-remote: could not list the runs before the push" >&2; exit 1; }
    echo "gate-remote: pushing $sha to $remote $branch"
    git push "$remote" "HEAD:refs/heads/$branch" \
        || { echo "gate-remote: push failed (an old $branch? scripts/gate-remote.sh --cleanup $1)" >&2; exit 1; }
    id=$(find_run "$branch" "$sha" "$before") || exit 1
    echo "gate-remote: watching run $id"
    conclusion=$(wait_run "$id") || { echo "gate-remote: run $id: no result, not a pass" >&2; exit 1; }
    mkdir -p "$dir" || exit 1
    rm -f "$dir/gate.log" "$dir/gate-warnings.txt"
    gh run download "$id" --name "$artifact" --dir "$dir" \
        || echo "gate-remote: could not download the $artifact artifact of run $id" >&2
    echo "gate-remote: run $id conclusion: ${conclusion:-<empty>} (log: $dir)"
    if [ "$conclusion" != success ]; then
        echo "gate-remote: run $id did not pass: $(explain "$conclusion")" >&2
        exit 1
    fi
    # The job's colour says the gate ran; the BLOCKING line says whether it passed.
    if ! grep -qE '^GATE [|] BLOCKING +[|] [^|]+[|] exit 0 ' "$dir/build/gate-summary.txt" 2> /dev/null; then
        echo "gate-remote: run $id ran, but its blocking step did not pass (build/gate-result/failures.txt in $dir)" >&2
        exit 1
    fi
}

[ "$#" -ge 1 ] || usage
use_launchd_agent
if [ "$1" = --cleanup ]; then
    [ "$#" -eq 2 ] || usage
    validate_task "$2"
    cleanup "$2"
    exit 0
fi
[ "$#" -le 2 ] || usage
validate_task "$1"
gate "$1" "${2:-build/gate/$1}"
