#!/bin/bash
# shellcheck disable=SC2016 # the expected texts are literal workflow lines; their $ must not expand
# Static self-test of .github/workflows/gate.yml (`make test-ci-scripts`, part of `make test`); no network, no run.
# The optional hosted gate pins one Xcode (XCODE_VERSION) and makes every process see it: sudo xcode-select -s, only
# on a GitHub-hosted runner, plus DEVELOPER_DIR and TEST_RUNNER_DEVELOPER_DIR, plus a clean-environment git check
# (the exit-72 failure of run 47027645177). No Metal Toolchain step (no SwiftTerm since TE-MIG-05). The trigger
# stays workflow_dispatch only. Runs actionlint (with shellcheck on the run blocks) when it is installed; its
# runner-label list predates the xcode-27 image, so that one finding is ignored.
# Exit status: 0 if every case passes, 1 otherwise.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
workflow="$script_dir/../.github/workflows/gate.yml"
failures=0
check() { # <name> <condition command...>
    local name=$1
    shift
    if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=$((failures + 1)); fi
}
has() { grep -qF -- "$1" "$workflow"; }
check "the workflow exists" test -f "$workflow"
check "the image is the versioned xcode-27 label" has "runs-on: xcode-27"
no_other_trigger() { ! grep -qE '^  (push|pull_request|pull_request_target|schedule|workflow_run):' "$workflow"; }
one_pin() { [ "$(grep -cE '^ +XCODE_VERSION: "[0-9]+\.[0-9]+(\.[0-9]+)?"$' "$workflow")" -eq 1 ]; }
check "the trigger is workflow_dispatch only" no_other_trigger
check "one pinned Xcode version" one_pin
check "xcode-select -s only on a GitHub-hosted runner" has '"${RUNNER_ENVIRONMENT:-}" != "github-hosted"'
check "xcode-select -s the pinned Xcode" has 'sudo -n xcode-select -s "$developer_dir"'
check "DEVELOPER_DIR for later steps" has 'echo "DEVELOPER_DIR=$developer_dir"'
check "TEST_RUNNER_DEVELOPER_DIR for later steps" has 'echo "TEST_RUNNER_DEVELOPER_DIR=$developer_dir"'
check "a clean-environment git must resolve into the pinned Xcode" has '"$developer_dir"/*) ;;'
no_metal() { ! grep -qiF "MetalToolchain" "$workflow"; }
check "no Metal Toolchain step (no SwiftTerm since TE-MIG-05)" no_metal
check "the gate step runs scripts/gate.sh" has "scripts/gate.sh < /dev/null"
check "the workflow calls scripts that exist" test -x "$script_dir/gate.sh" -a -x "$script_dir/derived-data-path.sh" \
    -a -x "$script_dir/gate-verdict.sh"
# ADR 2026-12-10-gate-job-green-when-it-ran: a later dispatch never cancels a queued run (no concurrency group).
no_group() { ! grep -qE '^ *concurrency:' "$workflow"; }
check "no concurrency group: every dispatch runs" no_group

if command -v actionlint > /dev/null 2>&1; then
    check "actionlint" actionlint -ignore 'label "xcode-27" is unknown' "$workflow"
else
    echo "SKIP actionlint (not installed)"
fi

if [ "$failures" -ne 0 ]; then
    echo "test-gate-workflow: $failures failure(s)"
    exit 1
fi
echo "test-gate-workflow: all passed"
