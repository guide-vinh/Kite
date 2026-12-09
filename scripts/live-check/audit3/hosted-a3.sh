#!/bin/bash
# CROSSMODE (2026-12-05 audit): A3.script step files in classic mode (real pointer, real keys, frontmost copy) on a
# GitHub-hosted runner, for hosted-pointer.sh when HOSTED_A3_LIST names a list file (one step file per line, relative
# to the checkout; `#` comments). Prints the same "================ IDLE WINDOW" summary and "evidence:" line as
# idle-window.sh, so hosted-pointer.sh copies, scrubs and summarizes it unchanged.
#
# Refuses anywhere but a GitHub-hosted runner: on a person's Mac the real pointer would move under their hand. Each
# step file runs at most A3_STEP_LIMIT_S seconds (default 600). Exit: 0 all passed, 1 a step file failed, 2 one was
# stopped or not run, 3 setup.
set -uo pipefail

if [ "${RUNNER_ENVIRONMENT:-}" != "github-hosted" ] || [ "${GITHUB_ACTIONS:-}" != "true" ]; then
    echo "hosted-a3: refusing: not a GitHub-hosted Actions runner" >&2
    exit 3
fi
LIST=${1:?usage: hosted-a3.sh <list file>}
LIMIT_S=${A3_STEP_LIMIT_S:-600}
HERE=$(cd "$(dirname "$0")" && pwd)
WORKTREE=$(git -C "$HERE" rev-parse --show-toplevel) || exit 3
MAIN=$(dirname "$(git -C "$WORKTREE" rev-parse --path-format=absolute --git-common-dir)")
cd "$WORKTREE" || exit 3
STAMP=$(date +%Y%m%d-%H%M)
EVID="$MAIN/build/evidence/CROSSMODE-$STAMP"
mkdir -p "$EVID"
say() { echo "hosted-a3: $*"; }

make generate > /dev/null || { say "make generate failed"; exit 3; }
make build > /dev/null || { tail -n 60 build/logs/build.log 2> /dev/null; say "make build failed"; exit 3; }
APP="$(scripts/derived-data-path.sh)/Build/Products/Debug/Kite.app"
swift build -c release --package-path scripts/live-check > /dev/null || { say "harness build failed"; exit 3; }
BIN="$(swift build -c release --package-path scripts/live-check --show-bin-path)"

LOCK="$MAIN/build/heavy.lock"
mkdir -p "$MAIN/build"
mkdir "$LOCK" || { say "heavy lock held ($(cat "$LOCK/owner" 2> /dev/null))"; exit 3; }
OWNER="hosted-a3-$$"
echo "$OWNER" > "$LOCK/owner"
cleanup() { rm -f "$LOCK/owner"; rmdir "$LOCK" 2> /dev/null || true; }
trap cleanup EXIT

# The name of a step file: its path below audit3/steps, so equal file names stay apart.
step_name() { local name=${1##*audit3/steps/}; echo "${name%.steps}"; }
# Every row this run owes, before the first one runs (pointer-verdict.py).
while IFS= read -r step; do
    case "$step" in "" | \#*) continue ;; esac
    printf '%s\tA3.script\t%s\n' "$(step_name "$step" | tr '/' '-')" "$(step_name "$step")"
done < "$LIST" > "$EVID/requested.txt"

worst=0
ROWS=()
while IFS= read -r step; do
    case "$step" in "" | \#*) continue ;; esac
    name=$(step_name "$step" | tr '/' '-')
    if [ ! -f "$WORKTREE/$step" ]; then
        # A fault of the list, not of the runner (ADR 2026-12-10-gate-job-green-when-it-ran): a NOT RUN row with the reason.
        mkdir -p "$EVID/$name"
        printf 'NOT RUN | A3.script | scripted walk | no step file %s (a fault of the step list) | -\n' "$step" \
            > "$EVID/$name/results.txt"
        ROWS+=("$(printf '%-8s %-24s %s' "NOT RUN" "$name" "no step file $step")")
        continue
    fi
    say "step file $step"
    set -m
    A3_SCRIPT="$WORKTREE/$step" "$BIN/kite-live-check" run --app "$APP" --lock-owner "$OWNER" --checks A3.script \
        --mode classic --round CROSSMODE --evidence "$EVID/$name" > "$EVID/$name.out" 2>&1 &
    child=$!
    set +m
    start=$(date +%s)
    while kill -0 "$child" 2> /dev/null; do
        if [ $(($(date +%s) - start)) -gt "$LIMIT_S" ]; then
            say "STOP: $name passed $LIMIT_S s"
            kill -INT -- "-$child" 2> /dev/null || true
            break
        fi
        sleep 1
    done
    wait "$child"
    status=$?
    [ "$status" -le "$worst" ] || worst=$status
    row=$(grep -E '^(PASS|FAIL|NOT RUN) \| ' "$EVID/$name/results.txt" 2> /dev/null | head -1)
    result=${row%% |*}
    detail=$(echo "$row" | awk -F' \\| ' '{ print substr($4, 1, 300) }')
    say "${result:-NOT RUN} $name: ${detail:-exit $status, no results.txt}" # Kept in the log if the job is cancelled.
    ROWS+=("$(printf '%-8s %-24s %s' "${result:-NOT RUN}" "$name" "${detail:-exit $status, no results.txt}")")
done < "$LIST"

echo "================ IDLE WINDOW $STAMP (crossmode A3, $(git rev-parse --short HEAD), classic) ================"
for row in "${ROWS[@]}"; do echo "$row"; done
echo "evidence: $EVID"
[ "$worst" -le 3 ] || worst=1
exit "$worst"
