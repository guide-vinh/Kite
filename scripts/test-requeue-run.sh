#!/bin/bash
# Self-test of scripts/requeue-run.sh and .github/workflows/requeue.yml (`make test-ci-scripts`, part of `make test`;
# ADR 2026-12-10-gate-job-green-when-it-ran), with a stub gh: no network. A run whose job got no hosted runner is re-run
# up to the attempt limit; a failed test run, a cancelled run and a run at the limit are left alone.
# Exit status: 0 if every case passes, 1 otherwise.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
requeue="$script_dir/requeue-run.sh"
workflow="$script_dir/../.github/workflows/requeue.yml"
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-requeue-run: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1 ($2)"; failures=$((failures + 1)); }

mkdir -p "$work/bin"
# The stub answers the --jq queries the script sends, from STUB_* variables, and logs every call.
cat > "$work/bin/gh" << 'EOF'
#!/bin/bash
echo "gh $*" >> "$STUB_LOG"
case "$*" in
    "api repos/o/r/actions/runs/7 "*) echo "${STUB_CONCLUSION} ${STUB_ATTEMPT} gate" ;;
    "api repos/o/r/actions/runs/7/attempts/"*) printf '%s\n' ${STUB_JOBS:-} ;;
    "api repos/o/r/check-runs/"*) echo "${STUB_ANNOTATION:-Process completed with exit code 2.}" ;;
    "run rerun 7 --repo o/r") exit "${STUB_RERUN_STATUS:-0}" ;;
    *) exit 1 ;;
esac
EOF
chmod +x "$work/bin/gh"
export STUB_LOG="$work/log" GH_REPO=o/r
not_acquired="The job was not acquired by Runner of type hosted even after multiple attempts"

# expect <name> <wanted exit> <wanted output> <rerun: yes|no> [<args>...]
expect() {
    local name=$1 wanted=$2 text=$3 rerun=$4 output status=0
    shift 4
    : > "$STUB_LOG"
    output=$(PATH="$work/bin:$PATH" "$requeue" "$@" 2>&1) || status=$?
    if [ "$status" -ne "$wanted" ]; then
        fail "$name" "exit $status, wanted $wanted: $output"
    elif ! grep -qF -- "$text" <<< "$output"; then
        fail "$name" "no \"$text\" in: $output"
    elif [ "$rerun" = yes ] && ! grep -qx 'gh run rerun 7 --repo o/r' "$STUB_LOG"; then
        fail "$name" "no rerun"
    elif [ "$rerun" = no ] && grep -q 'run rerun' "$STUB_LOG"; then
        fail "$name" "re-ran"
    else
        pass "$name"
    fi
}

STUB_CONCLUSION=failure STUB_ATTEMPT=1 STUB_JOBS=11 STUB_ANNOTATION=$not_acquired \
    expect "no runner took the job: re-run" 0 "requeue: rerun gate run 7: 1 job(s) got no runner, attempt 1 of 5" yes 7
STUB_CONCLUSION=failure STUB_ATTEMPT=4 STUB_JOBS=11 STUB_ANNOTATION=$not_acquired \
    expect "below the limit: re-run again" 0 "attempt 4 of 5" yes 7
STUB_CONCLUSION=failure STUB_ATTEMPT=5 STUB_JOBS=11 STUB_ANNOTATION=$not_acquired \
    expect "at the limit: left, with a warning" 0 "::warning::requeue: gate run 7 got no hosted runner in 5 attempts" no 7
STUB_CONCLUSION=failure STUB_ATTEMPT=1 STUB_JOBS=11 STUB_ANNOTATION=$not_acquired \
    expect "--dry-run decides without re-running" 0 "requeue: rerun gate run 7" no --dry-run 7
STUB_CONCLUSION=failure STUB_ATTEMPT=1 STUB_JOBS=11 \
    expect "a run that failed on the runner: left" 0 "it failed, but not for want of a runner" no 7
STUB_CONCLUSION=failure STUB_ATTEMPT=1 STUB_JOBS="" \
    expect "a failed run without a failed job: left" 0 "not for want of a runner" no 7
STUB_CONCLUSION=cancelled STUB_ATTEMPT=1 STUB_JOBS=11 STUB_ANNOTATION=$not_acquired \
    expect "a run a person cancelled: left" 0 "conclusion cancelled, not failure" no 7
STUB_CONCLUSION=success STUB_ATTEMPT=1 \
    expect "a green run: left" 0 "conclusion success, not failure" no 7
STUB_CONCLUSION=failure STUB_ATTEMPT=1 STUB_JOBS=11 STUB_ANNOTATION=$not_acquired STUB_RERUN_STATUS=1 \
    expect "a re-run gh refuses: exit 1" 1 "gh run rerun 7 failed" yes 7
STUB_CONCLUSION=failure STUB_ATTEMPT=1 expect "a run gh cannot read: exit 1" 1 "cannot read run 8" no 8
expect "a run id that is not a number: exit 64" 64 "usage:" no "7;x"

# The workflow: on completed gate and live-pointer runs, only for failed ones, the run id through env, the script runs.
# shellcheck disable=SC2016 # the workflow's own text
for text in 'workflows: [gate, live-pointer]' "if: github.event.workflow_run.conclusion == 'failure'" \
    'actions: write' 'checks: read' 'RUN_ID: ${{ github.event.workflow_run.id }}' 'scripts/requeue-run.sh "$RUN_ID" || status=$?' \
    "if: steps.checkout.outcome == 'success'" "if: steps.checkout.outcome != 'success'"; do
    if grep -qF -- "$text" "$workflow"; then pass "requeue.yml: $text"; else fail "requeue.yml: $text" "missing"; fi
done
if command -v actionlint > /dev/null 2>&1; then
    if actionlint "$workflow"; then pass actionlint; else fail actionlint "findings"; fi
fi
if command -v shellcheck > /dev/null 2>&1; then
    if shellcheck "$requeue" "$script_dir/test-requeue-run.sh"; then pass shellcheck; else fail shellcheck "findings"; fi
fi
[ "$failures" -eq 0 ] || { echo "test-requeue-run: $failures case(s) failed"; exit 1; }
echo "test-requeue-run: all cases passed"
