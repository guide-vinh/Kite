#!/bin/bash
# The gate binding of a release (brief RELCHECK item 2; ADR 2026-12-03-the-gate-runs-locally): finds the passing local
# gate record (scripts/gate-local.sh) that covers a commit, for scripts/release.sh's preflight.
#
# Usage:
#   scripts/gate-record.sh <repo root> [<ref>]   (ref defaults to HEAD)
#     Looks at <ref> and its last MAX_ANCESTORS ancestors (git rev-list), nearest first, for <build>/gate-results/
#     <sha>.txt. A record is accepted when it has "sha: <sha>" and "exit: 0" and nothing but release bookkeeping
#     changed since that commit: `git diff --name-only <sha>..<ref>` is empty, or exactly project.yml and every
#     changed line of project.yml is a MARKETING_VERSION or CURRENT_PROJECT_VERSION line (dist.sh's release commit).
#     Prints the accepted record's path (and, when it is an ancestor's, why it counts); otherwise prints why each
#     record found was refused and how to gate <ref>.
#     <build> is the main checkout's build folder (the parent of `git rev-parse --git-common-dir`), as gate-local.sh
#     writes it; KITE_GATE_BUILD_DIR overrides it (tests).
# Exit status: 0 with an accepted record, 1 without one, 2 on bad arguments or a ref that is not a commit.
set -uo pipefail

readonly MAX_ANCESTORS=20
readonly RELEASE_FILE=project.yml
readonly LISTED_FILES=3
readonly BOOKKEEPING_LINE='^[-+][[:space:]]*(MARKETING_VERSION|CURRENT_PROJECT_VERSION):'

die() { echo "gate-record: $1" >&2; exit "${2:-1}"; }

[ $# -ge 1 ] && [ $# -le 2 ] || die "usage: scripts/gate-record.sh <repo root> [<ref>]" 2
root=$1
ref=${2:-HEAD}
target=$(git -C "$root" rev-parse --verify --quiet "$ref^{commit}") || die "'$ref' is not a commit in $root" 2
common=$(cd "$root" && cd "$(git rev-parse --git-common-dir)" && pwd -P) || die "cannot find the git folder of $root" 2
results="${KITE_GATE_BUILD_DIR:-$(dirname "$common")/build}/gate-results"

# only_bookkeeping <sha>: the changes since <sha> are nothing or only version/build lines of project.yml.
only_bookkeeping() {
    local names changed
    names=$(git -C "$root" diff --name-only "$1" "$target") || return 1
    [ -n "$names" ] || return 0
    if [ "$names" != "$RELEASE_FILE" ]; then
        reason="$(grep -c . <<< "$names") files changed since, e.g. $(head -n "$LISTED_FILES" <<< "$names" | tr '\n' ' ')"
        return 1
    fi
    changed=$(git -C "$root" diff -U0 "$1" "$target" -- "$RELEASE_FILE" | grep -E '^[-+]' | grep -vE '^(\+\+\+|---) ')
    if grep -vqE "$BOOKKEEPING_LINE" <<< "$changed"; then
        reason="$RELEASE_FILE changed beyond MARKETING_VERSION and CURRENT_PROJECT_VERSION since"
        return 1
    fi
}

refusals=""
while IFS= read -r sha; do
    record="$results/$sha.txt"
    [ -f "$record" ] || continue
    if ! grep -qxF "sha: $sha" "$record" || ! grep -qxF "exit: 0" "$record"; then
        refusals+="  $record: not a passing record ($(grep -m 1 '^exit:' "$record" || echo 'no exit line'))"$'\n'
        continue
    fi
    reason=""
    if only_bookkeeping "$sha"; then
        echo "$record"
        [ "$sha" = "$target" ] || echo "gate-record: gated ${sha:0:12}; since then only release bookkeeping ($RELEASE_FILE version/build) changed"
        exit 0
    fi
    refusals+="  $record: $reason"$'\n'
done < <(git -C "$root" rev-list --max-count="$MAX_ANCESTORS" "$target")

echo "gate-record: no passing gate record covers ${target:0:12} in $results" >&2
[ -z "$refusals" ] || printf 'gate-record: records found but refused:\n%s' "$refusals" >&2
echo "gate-record: run scripts/gate-local.sh ${target:0:12} first" >&2
exit 1
