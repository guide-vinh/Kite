#!/bin/bash
# Self-test of scripts/gate-remote.sh (`make test-ci-scripts`, part of `make test`; no network, no real git or gh):
# stub `git`, `gh` and `launchctl` on PATH log their arguments. Cases: bad task names (empty, upper case, leading dot
# or dash, a slash, spaces, "main") exit 2 and call nothing; bad usage exits 2; a good name pushes HEAD to
# gate/<task> without --force, watches the run of that commit, downloads gate-log into the given dir and exits 0 on
# success, 1 on failure; a run that never appears exits 1; --cleanup deletes gate/<task> and validates the name;
# SSH_AUTH_SOCK comes from launchctl when unset and is kept when set. The timing-budget guard
# (scripts/check-timing-budget-tags.sh, CI2) passes on the repository and fails on fake trees that break it.
# Runs shellcheck on the scripts when it is installed.
# Exit status: 0 if every case passes, 1 otherwise.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
gate_remote="$script_dir/gate-remote.sh"

work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-gate-remote: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
mkdir -p "$work/bin"
export STUB_LOG="$work/calls"

cat > "$work/bin/git" << 'EOF'
#!/bin/bash
echo "git $* SSH_AUTH_SOCK=${SSH_AUTH_SOCK:-}" >> "$STUB_LOG"
[ "$1" = rev-parse ] && echo 0123456789abcdef0123456789abcdef01234567
exit "${STUB_GIT_STATUS:-0}"
EOF
cat > "$work/bin/gh" << 'EOF'
#!/bin/bash
echo "gh $*" >> "$STUB_LOG"
case "$1 $2" in
    "run list") [ -n "${STUB_NO_RUN:-}" ] || echo 4242 ;;
    "run watch") exit "${STUB_WATCH_STATUS:-0}" ;;
    "run download") while [ "$#" -gt 0 ]; do [ "$1" = --dir ] && touch "$2/gate.log"; shift; done ;;
    "run view") echo "${STUB_CONCLUSION:-success}" ;;
esac
EOF
cat > "$work/bin/launchctl" << 'EOF'
#!/bin/bash
echo /launchd/agent.sock
EOF
chmod +x "$work/bin/git" "$work/bin/gh" "$work/bin/launchctl"

failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }
run() { # <args...>: runs gate-remote.sh with the stubs; status in $status, output in $work/out
    : > "$STUB_LOG"
    (cd "$work" && PATH="$work/bin:$PATH" KITE_GATE_FIND_TRIES=2 KITE_GATE_FIND_INTERVAL=0 \
        "$gate_remote" "$@") > "$work/out" 2>&1
    status=$?
}
expect_status() { # <expected> <name>
    if [ "$status" -eq "$1" ]; then pass "$2"; else fail "$2" "exit $status, expected $1"; fi
}
# shellcheck disable=SC2329 # invoked through check()
calls_have() { grep -qF -- "$1" "$STUB_LOG"; }
check() { # <name> <condition command...>
    local name=$1
    shift
    if "$@"; then pass "$name"; else fail "$name"; fi
}

for bad in "" "Upper" ".dot" "-dash" "_under" "a/b" "a b" "main" "gate/x" "x;y"; do
    run "$bad"
    expect_status 2 "bad name '$bad' exits 2"
    check "bad name '$bad' calls nothing" test ! -s "$STUB_LOG"
    run --cleanup "$bad"
    expect_status 2 "cleanup of bad name '$bad' exits 2"
    check "cleanup of bad name '$bad' calls nothing" test ! -s "$STUB_LOG"
done

run
expect_status 2 "no arguments exits 2"
run a b c
expect_status 2 "three arguments exits 2"
run --cleanup
expect_status 2 "cleanup without a task exits 2"

unset SSH_AUTH_SOCK
run ci1-smoke.v2 "$work/logs"
expect_status 0 "a successful run exits 0"
check "pushes HEAD to gate/<task>" calls_have "git push origin HEAD:refs/heads/gate/ci1-smoke.v2"
check "never force pushes" bash -c "! grep -qE -- '--force|-f |\\+HEAD' '$STUB_LOG'"
check "SSH_AUTH_SOCK from launchctl when unset" calls_have "SSH_AUTH_SOCK=/launchd/agent.sock"
check "finds the run of that commit" \
    calls_have "--branch gate/ci1-smoke.v2 --commit 0123456789abcdef0123456789abcdef01234567"
check "watches the run" calls_have "gh run watch 4242 --exit-status"
check "downloads gate-log into the dir" calls_have "gh run download 4242 --name gate-log --dir $work/logs"
check "the log is in the dir" test -f "$work/logs/gate.log"
check "prints the conclusion" grep -qF "conclusion: success" "$work/out"

SSH_AUTH_SOCK=/own/agent.sock run ci1-smoke
check "keeps SSH_AUTH_SOCK when set" calls_have "SSH_AUTH_SOCK=/own/agent.sock"
check "default log dir is build/gate/<task>" calls_have "--dir build/gate/ci1-smoke"

STUB_WATCH_STATUS=1 STUB_CONCLUSION=failure run ci1-smoke
expect_status 1 "a failed run exits 1"
check "a failed run still downloads the log" calls_have "gh run download 4242"
check "a failed run prints the conclusion" grep -qF "conclusion: failure" "$work/out"

STUB_NO_RUN=1 run ci1-smoke
expect_status 1 "a run that never appears exits 1"
check "no watch without a run" bash -c "! grep -qF 'run watch' '$STUB_LOG'"

STUB_GIT_STATUS=1 run ci1-smoke
expect_status 1 "a failed push exits 1"
check "no run lookup after a failed push" bash -c "! grep -qF 'gh run' '$STUB_LOG'"

run --cleanup ci1-smoke
expect_status 0 "cleanup exits 0"
check "cleanup deletes gate/<task>" calls_have "git push origin --delete gate/ci1-smoke"

# Timing-budget guard (CI2): the repository passes; a fake tree with an untagged measuring test, a tag without its
# condition, or a stale exemption fails.
timing_check="$script_dir/check-timing-budget-tags.sh"
check "timing-budget guard passes on the repository" "$timing_check" "$script_dir/.."
fake="$work/fake"
timing_case() { # <name> <expected status> <swift source> <exempt line>
    rm -rf "${fake:?}"
    mkdir -p "$fake/scripts" "$fake/AppTests"
    printf '%s\n' "$3" > "$fake/AppTests/ATests.swift"
    printf '# reviewed\n%s\n' "$4" > "$fake/scripts/timing-budget-exempt.txt"
    "$timing_check" "$fake" > /dev/null 2>&1
    expect_status_of "$?" "$2" "$1"
}
expect_status_of() { # <status> <expected> <name>
    if [ "$1" -eq "$2" ]; then pass "$3"; else fail "$3" "exit $1, expected $2"; fi
}
measured='let t = ContinuousClock().measure { work() }'
timing_case "timing guard: a tagged measuring test passes" 0 \
    "@Test(.tags(.timingBudget), .runsTimingBudget) func a() { $measured }" ""
timing_case "timing guard: an untagged measuring test fails" 1 "@Test func a() { $measured }" ""
timing_case "timing guard: an exempt measuring test passes" 0 "@Test func a() { $measured }" \
    "AppTests/ATests.swift prints only"
timing_case "timing guard: a tag without its condition fails" 1 "@Test(.tags(.timingBudget)) func a() { $measured }" ""
timing_case "timing guard: a stale exemption fails" 1 "@Test func a() {}" "AppTests/ATests.swift prints only"
timing_case "timing guard: an opt-in perf test is not scanned" 0 \
    "// KITE_PERF_TESTS
@Test func a() { $measured }" ""

if command -v shellcheck > /dev/null 2>&1; then
    if shellcheck "$gate_remote" "$timing_check" "${BASH_SOURCE[0]}"; then pass "shellcheck"; else fail "shellcheck"; fi
else
    echo "SKIP shellcheck (not installed)"
fi

if [ "$failures" -eq 0 ]; then
    echo "test-gate-remote: all cases passed"
    exit 0
fi
echo "test-gate-remote: $failures failure(s)"
exit 1
