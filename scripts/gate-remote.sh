#!/bin/bash
# Remote clean gate (briefs CI1, CI2): runs .github/workflows/gate.yml on the self-hosted runner for HEAD.
#   scripts/gate-remote.sh <task> [<log-dir>]   push HEAD to origin gate/<task> (no force), find the gate run that
#                                               push created (a run of that branch and commit that did not exist
#                                               before the push), wait until it completes, download its gate-log
#                                               artifact into <log-dir> (default build/gate/<task>), print the
#                                               conclusion and, when it is not success, why.
#   scripts/gate-remote.sh --cleanup <task>     delete the remote branch gate/<task>.
# <task> must match ^[a-z0-9][a-z0-9._-]*$ and must not be "main". Never pushes main, never force pushes.
# Exit status: 0 only if that run concluded success (or the cleanup worked); 1 for any other conclusion (empty,
# cancelled, timed_out, failure, ...), a run that never appears or never completes, or a failed step; 2 on bad usage.
# gh errors while finding or watching the run are retried up to the limits below and never read as a result.
# Overridable for tests: KITE_GATE_REMOTE (default origin), KITE_GATE_FIND_TRIES / KITE_GATE_FIND_INTERVAL (finding
# the run after the push), KITE_GATE_WATCH_TRIES / KITE_GATE_WATCH_INTERVAL (gh run watch / view attempts until the
# run completes; 30 x 30 s rides out about 15 minutes of gh or network errors).
set -uo pipefail

readonly workflow=gate.yml
readonly artifact=gate-log
readonly remote=${KITE_GATE_REMOTE:-origin}
readonly find_tries=${KITE_GATE_FIND_TRIES:-60}
readonly find_interval=${KITE_GATE_FIND_INTERVAL:-5}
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

find_run() { # <branch> <sha> <ids before the push>: prints the id of the run the push created
    local branch=$1 sha=$2 before=$3 try ids id
    for ((try = 1; try <= find_tries; try++)); do
        if ids=$(list_runs "$branch" "$sha"); then
            for id in $ids; do
                # A run that existed before the push (an older, maybe cancelled run of the same commit) is not ours.
                if ! grep -qxF -- "$id" <<< "$before"; then
                    echo "$id"
                    return 0
                fi
            done
        else
            echo "gate-remote: gh run list failed (try $try of $find_tries), retrying" >&2
        fi
        sleep "$find_interval"
    done
    echo "gate-remote: no new $workflow run for $sha on $branch after $find_tries tries" >&2
    return 1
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
