#!/bin/bash
# Self-test of the live-pointer job's result (`make test-ci-scripts`, part of `make test`; ADR
# 2026-12-09-live-pointer-job-is-red-on-a-failed-row): scripts/live-check/pointer-verdict.py on fixture evidence folders
# (pass, fail, not run, person, no results file, stopped), and that the workflow hands its result on unchanged.
# Exit status: 0 if every case passes, 1 otherwise.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
verdict=(python3 -I "$script_dir/live-check/pointer-verdict.py")
workflow="$script_dir/../.github/workflows/live-pointer.yml"
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-pointer-verdict: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1 ($2)"; failures=$((failures + 1)); }

# evidence <name> [<step> <results.txt status or ->]...: a folder with one requested A3 row per step; "-": no results.txt.
evidence() {
    local folder="$work/$1" step part
    mkdir -p "$folder"
    shift
    while [ $# -ge 2 ]; do
        step=$1 part="a3-${1//\//-}"
        printf '%s\tA3.script\t%s\n' "$part" "$step" >> "$folder/requested.txt"
        mkdir -p "$folder/$part"
        if [ "$2" != - ]; then
            printf 'mode: classic\n%s | A3.script | scripted walk | detail of %s | shot.png\nPASS 0, FAIL 0; exit 0\n' \
                "$2" "$step" > "$folder/$part/results.txt"
        fi
        shift 2
    done
}

# expect <name> <folder> <harness exit> <wanted exit> <wanted line start>
expect() {
    local output status=0
    output=$("${verdict[@]}" "$work/$2" "$3") || status=$?
    if [ "$status" -ne "$4" ]; then
        fail "$1" "exit $status, wanted $4: $output"
    elif ! tr -s ' ' <<< "$output" | grep -qF -- "$5"; then
        fail "$1" "no \"$5\" in: $output"
    else
        pass "$1"
    fi
}

evidence pass hubicon/h1 PASS hubicon/h2 PASS
evidence fail hubicon/h1 PASS attention/h1-split FAIL
evidence notrun hubicon/h1 PASS hubicon/h2 "NOT RUN"
evidence queued hubicon/h1 QUEUED
evidence person hubicon/h1 PASS hubicon/h2 PERSON
evidence noresults hubicon/h1 PASS hubicon/h2 -
evidence samename attention/h1-split FAIL crossmode/h1-split PASS
evidence norow hubicon/h1 PASS
printf 'a3-hubicon-h1\tIW.term\tIW.term\n' >> "$work/norow/requested.txt"
evidence extra hubicon/h1 PASS
printf 'FAIL | IW.term | terminal | /Users/someone/x is wrong | -\n' >> "$work/extra/a3-hubicon-h1/results.txt"
evidence empty
# HARNESSSTUCK: idle-window.sh stopped a part (no results.txt, or results.txt without the row): stopped.txt names why.
evidence stopped hubicon/h1 - hubicon/h2 PASS
echo "part a3-hubicon-h1 passed 600 s" > "$work/stopped/a3-hubicon-h1/stopped.txt"
evidence stoppednorow hubicon/h1 PASS
printf 'a3-hubicon-h1\tIW.term\tIW.term\n' >> "$work/stoppednorow/requested.txt"
echo "another app (com.apple.finder) took the front" > "$work/stoppednorow/a3-hubicon-h1/stopped.txt"

expect "every row passed: green" pass 0 0 "verdict: green"
expect "a failed row: red" fail 1 1 "verdict: red: 1 FAIL"
expect "the failed step file is named" fail 1 1 "FAIL attention/h1-split detail of attention/h1-split"
expect "a failed row is red whatever the harness exit" fail 0 1 "verdict: red: 1 FAIL"
expect "a requested row NOT RUN: red although the harness exits 0" notrun 0 1 "verdict: red: 1 NOT RUN"
expect "a queued row counts as NOT RUN" queued 2 1 "NOT RUN hubicon/h1"
expect "a PERSON row does not count" person 0 0 "verdict: green"
expect "no results file: its row is NOT RUN" noresults 0 1 "NOT RUN hubicon/h2 no results.txt"
expect "a requested row missing from results.txt: NOT RUN" norow 0 1 "NOT RUN IW.term no row in results.txt"
expect "equal file names stay apart" samename 1 1 "rows: PASS 1, FAIL 1, NOT RUN 0, PERSON 0"
expect "an unrequested FAIL row counts, without the home folder" extra 0 1 "FAIL IW.term ~/x is wrong"
expect "nothing requested: red" empty 0 1 "verdict: red: no requested rows"
expect "no evidence folder: red" missing 3 1 "no requested rows, harness exit 3 (setup)"
expect "the harness stopped after its rows: red" pass 2 1 "harness exit 2 (stopped)"
expect "a stopped part's row is NOT RUN with the stop reason" stopped 2 1 "NOT RUN hubicon/h1 part stopped: part a3-hubicon-h1 passed 600 s"
expect "the rows after a stopped part keep their result" stopped 2 1 "PASS hubicon/h2"
expect "a stopped part's missing row names the reason" stoppednorow 2 1 "NOT RUN IW.term part stopped: another app (com.apple.finder) took the front"

# HARNESSSTUCK: idle-window.sh goes on after a stopped part only on the GitHub-hosted runner with the hosted flag; a
# person's Mac (any variable missing) keeps the stop of the whole run.
idle="$script_dir/live-check/idle-window.sh"
gate=$(sed -n '/^CONTINUE_AFTER_STOP=0$/,/^fi$/p' "$idle")
continues() { env -i KITE_LIVE_CHECK_HOSTED="$1" RUNNER_ENVIRONMENT="$2" GITHUB_ACTIONS="$3" bash -c "$gate"$'\necho $CONTINUE_AFTER_STOP'; }
if [ "$(continues 1 github-hosted true)" = 1 ] && [ "$(continues "" github-hosted true)" = 0 ] \
    && [ "$(continues 1 "" "")" = 0 ] && [ "$(continues 1 self-hosted true)" = 0 ] && [ "$(continues 1 github-hosted "")" = 0 ]; then
    pass "idle-window.sh goes on after a stopped part on the hosted runner with the flag only"
else
    fail "idle-window.sh goes on after a stopped part on the hosted runner with the flag only" "gate: $gate"
fi

# The workflow (ADR 2026-12-10-gate-job-green-when-the-workflow-started): the checks' step hands a setup exit of the
# script on as a not-run record, a step that cannot run records KITE_NOT_RUN and ends green, checkout and the package
# resolve are retried, and the Verdict step writes the not-run line; nothing ends red on purpose.
# shellcheck disable=SC2016 # the workflow's own text
for text in 'scripts/live-check/hosted-pointer.sh || status=$?' 'echo "KITE_NOT_RUN=live checks: hosted-pointer.sh exit $status' \
    'not_run() { echo "KITE_NOT_RUN=$1: ' "id: checkout3" "if: steps.checkout2.outcome == 'failure'" \
    'scripts/ci-retry.sh "$RETRY_ATTEMPTS" "$RETRY_PAUSE_SECONDS" "$log" -- make resolve-pins' \
    "if: env.KITE_NOT_RUN == '' && steps.build.outcome == 'success'" 'scripts/gate-verdict.sh --not-run "$reason" "$out"'; do
    if grep -qF -- "$text" "$workflow"; then pass "live-pointer.yml: $text"; else fail "live-pointer.yml: $text" "missing"; fi
done
if ! grep -qE '(^|[^_])exit [1-9]|::error::' "$workflow"; then
    pass "live-pointer.yml: no step exits red or writes an error on purpose"
else
    fail "live-pointer.yml: no step exits red or writes an error on purpose" "$(grep -nE '(^|[^_])exit [1-9]|::error::' "$workflow" | head -3)"
fi
for step in Verdict Summary "Upload evidence"; do
    if grep -A1 -x "      - name: $step" "$workflow" | grep -qx '        if: always()'; then
        pass "$step runs on red too"
    else
        fail "$step runs on red too" "no if: always()"
    fi
done
# ADR 2026-12-09-live-pointer-job-green-when-it-measured: the script exits 0 when the harness ran (0, 1 and 2), its own
# exit otherwise (the workflow makes that a not-run record), and every FAIL and NOT RUN row lands in failures.txt.
hosted="$script_dir/live-check/hosted-pointer.sh"
# shellcheck disable=SC2016 # the script's own text
ending=$(sed -n '/^case "\$status" in$/,/^esac$/p' "$hosted" | tr -s ' ')
# shellcheck disable=SC2016,SC1010 # the script's own text
expected=$(printf '%s\n' 'case "$status" in' ' 0 | 1 | 2) exit 0 ;;' ' *) exit "$status" ;;' 'esac')
if [ "$ending" = "$expected" ] && [ "$(tail -1 "$hosted")" = "esac" ]; then
    pass "the hosted script is green when the harness ran, red only without a setup"
else
    fail "the hosted script is green when the harness ran, red only without a setup" "changed: $ending"
fi
mkdir -p "$work/fail"; printf 'PASS      a  ok\nFAIL      b  no\nNOT RUN   c  none\nPERSON    d  eyes\nrows: x\n' > "$work/fail/verdict.txt"
line=$(grep -F 'failures.txt' "$hosted" | grep -v '^#')
OUT="$work/fail" bash -c "$line"
if [ "$(awk '{print $NF}' "$work/fail/failures.txt" | tr '\n' ,)" = "no,none," ]; then
    pass "failures.txt lists the FAIL and NOT RUN rows only"
else
    fail "failures.txt lists the FAIL and NOT RUN rows only" "$(tr '\n' '|' < "$work/fail/failures.txt")"
fi

# ADR 2026-12-10-gate-job-green-when-it-ran: a step file the hosted list names that does not exist is a NOT RUN row
# with its reason (hosted-step-list.sh), the others still run; a missing list file is one NOT RUN row.
steplist="$script_dir/live-check/hosted-step-list.sh"
mkdir -p "$work/a3/steps/basics" "$work/listed"
touch "$work/a3/steps/basics/e01-open.steps"
printf '# comment\n\nsteps/basics/e01-open.steps\nbasics/r03-quitred.steps\n' > "$work/a3/list.txt"
found=$("$steplist" "$work/a3/list.txt" "$work/a3" "$work/listed" 2> /dev/null)
if [ "$found" = "$work/a3/steps/basics/e01-open.steps" ]; then
    pass "the step files that exist still run"
else
    fail "the step files that exist still run" "printed: $found"
fi
output=$("${verdict[@]}" "$work/listed" 0)
if grep -qF "NOT RUN   basics/r03-quitred        no step file basics/r03-quitred.steps" <<< "$output" \
    && [ "$(grep -c '^NOT RUN' <<< "$output")" -eq 1 ]; then
    pass "a missing step file is one NOT RUN row with its reason"
else
    fail "a missing step file is one NOT RUN row with its reason" "$output"
fi
mkdir -p "$work/nolist"
"$steplist" "$work/a3/absent.txt" "$work/a3" "$work/nolist" > /dev/null 2>&1
output=$("${verdict[@]}" "$work/nolist" 0)
if grep -qF "NOT RUN   absent                    no list file absent.txt" <<< "$output"; then
    pass "a missing list file is a NOT RUN row"
else
    fail "a missing list file is a NOT RUN row" "$output"
fi
# shellcheck disable=SC2016 # the script's own text
if grep -qF '"$HERE/hosted-step-list.sh" "$A3_LIST" "$HERE/audit3" "$LISTED"' "$hosted" \
    && grep -qF "cat \"\$LISTED/requested.txt\" >> \"\$OUT/requested.txt\"" "$hosted"; then
    pass "the hosted script runs the list through hosted-step-list.sh and keeps its rows"
else
    fail "the hosted script runs the list through hosted-step-list.sh and keeps its rows" "changed"
fi
if ! grep -qE '^ *concurrency:' "$workflow"; then
    pass "no concurrency group: a later run never cancels a queued one"
else
    fail "no concurrency group: a later run never cancels a queued one" "concurrency in live-pointer.yml"
fi

if command -v shellcheck > /dev/null 2>&1; then
    if shellcheck "$script_dir/test-pointer-verdict.sh" "$steplist"; then pass shellcheck; else fail shellcheck "findings"; fi
fi
[ "$failures" -eq 0 ] || { echo "test-pointer-verdict: $failures case(s) failed"; exit 1; }
echo "test-pointer-verdict: all cases passed"
