#!/bin/bash
# Remote clean gate (briefs CI1, CI2): runs .github/workflows/gate.yml on the self-hosted runner for HEAD.
#   scripts/gate-remote.sh <task> [<log-dir>]   push HEAD to origin gate/<task> (no force), wait for that commit's
#                                               gate run (gh run watch), download its gate-log artifact into
#                                               <log-dir> (default build/gate/<task>), print the conclusion.
#   scripts/gate-remote.sh --cleanup <task>     delete the remote branch gate/<task>.
# <task> must match ^[a-z0-9][a-z0-9._-]*$ and must not be "main". Never pushes main, never force pushes.
# Exit status: 0 if the gate succeeded (or the cleanup worked), 1 if the gate failed or a step failed, 2 on bad usage.
# Overridable for tests: KITE_GATE_REMOTE (default origin), KITE_GATE_FIND_TRIES / KITE_GATE_FIND_INTERVAL (finding
# the run after the push).
set -uo pipefail

readonly workflow=gate.yml
readonly artifact=gate-log
readonly remote=${KITE_GATE_REMOTE:-origin}
readonly find_tries=${KITE_GATE_FIND_TRIES:-60}
readonly find_interval=${KITE_GATE_FIND_INTERVAL:-5}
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

find_run() { # <branch> <sha>: prints the run id of that commit's gate run
    local branch=$1 sha=$2 try id
    for ((try = 1; try <= find_tries; try++)); do
        id=$(gh run list --workflow "$workflow" --branch "$branch" --commit "$sha" --event push --limit 1 \
            --json databaseId --jq '.[0].databaseId // empty') || return 1
        if [ -n "$id" ]; then
            echo "$id"
            return 0
        fi
        sleep "$find_interval"
    done
    echo "gate-remote: no $workflow run for $sha on $branch after $find_tries tries" >&2
    return 1
}

cleanup() { # <task>
    local branch="gate/$1"
    git push "$remote" --delete "$branch" || { echo "gate-remote: could not delete $remote $branch" >&2; exit 1; }
    echo "gate-remote: deleted $remote $branch"
}

gate() { # <task> <log-dir>
    local branch="gate/$1" dir=$2 sha id conclusion
    sha=$(git rev-parse --verify HEAD) || exit 1
    echo "gate-remote: pushing $sha to $remote $branch"
    git push "$remote" "HEAD:refs/heads/$branch" \
        || { echo "gate-remote: push failed (an old $branch? scripts/gate-remote.sh --cleanup $1)" >&2; exit 1; }
    id=$(find_run "$branch" "$sha") || exit 1
    echo "gate-remote: watching run $id"
    gh run watch "$id" --exit-status > /dev/null
    mkdir -p "$dir" || exit 1
    rm -f "$dir/gate.log" "$dir/gate-warnings.txt"
    gh run download "$id" --name "$artifact" --dir "$dir" \
        || echo "gate-remote: could not download the $artifact artifact of run $id" >&2
    conclusion=$(gh run view "$id" --json conclusion --jq .conclusion) || exit 1
    echo "gate-remote: run $id conclusion: $conclusion (log: $dir)"
    [ "$conclusion" = success ]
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
