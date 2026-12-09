#!/bin/bash
# Self-test of scripts/gate-remote.sh (`make test-ci-scripts`, part of `make test`; no network, no real git or gh):
# stub `git`, `gh` and `launchctl` on PATH log their arguments. Cases: bad task names (empty, upper case, leading dot
# or dash, a slash, spaces, "main") exit 2 and call nothing; bad usage exits 2; a good name pushes HEAD to
# gate/<task> without --force, watches the run that push created (older runs of the same commit are ignored),
# retries gh API errors while watching up to the limit, downloads gate-log into the given dir and exits 0 only on the
# conclusion success; failure, an empty conclusion, cancelled, timed_out, a run that never completes and a run that
# never appears exit 1; finding the run waits by wall-clock time (a fake clock: stub `date +%s`, stub `sleep` advances
# it): a run that appears after more polls than the old 60-try limit is found, rate-limit answers wait for the reset
# time (capped) or back off, and a run that never appears exits 1 after the timeout with the `gh run list` command to
# find it; --cleanup deletes gate/<task> and validates the name;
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
export STUB_LOG="$work/calls" STUB_STATE="$work/state"

cat > "$work/bin/git" << 'EOF'
#!/bin/bash
echo "git $* SSH_AUTH_SOCK=${SSH_AUTH_SOCK:-}" >> "$STUB_LOG"
[ "$1" = rev-parse ] && echo 0123456789abcdef0123456789abcdef01234567
[ "$1" = push ] && [ "${STUB_GIT_STATUS:-0}" -eq 0 ] && touch "$STUB_STATE/pushed"
exit "${STUB_GIT_STATUS:-0}"
EOF
# gh: `run list` prints the STUB_OLD_RUNS ids (runs of the same commit from before the push) and, once git pushed,
# the new run 4242 unless STUB_NO_RUN is set; old ids come first so a script taking the first id would watch them.
# STUB_RUN_AFTER_POLLS: the new run shows from that post-push `run list` on; the first STUB_RATE_LIMIT_POLLS post-push
# lists answer a rate-limit error; `api rate_limit` prints the fake clock + STUB_RATE_RESET_IN, or fails when unset.
# `run view` fails STUB_VIEW_FAILS times (an API timeout), then prints "<STUB_STATUS> <STUB_CONCLUSION>".
cat > "$work/bin/gh" << 'EOF'
#!/bin/bash
echo "gh $*" >> "$STUB_LOG"
case "$1 $2" in
    "run list")
        polls=0
        if [ -f "$STUB_STATE/pushed" ]; then
            polls=$(($(cat "$STUB_STATE/polls" 2> /dev/null || echo 0) + 1))
            echo "$polls" > "$STUB_STATE/polls"
        fi
        if [ "$polls" -ge 1 ] && [ "$polls" -le "${STUB_RATE_LIMIT_POLLS:-0}" ]; then
            echo "HTTP 403: API rate limit exceeded for user ID 1. (https://api.github.com/repos/x/y/actions/runs)" >&2
            exit 1
        fi
        for id in ${STUB_OLD_RUNS:-}; do echo "$id"; done
        if [ "$polls" -ge "${STUB_RUN_AFTER_POLLS:-1}" ] && [ -z "${STUB_NO_RUN:-}" ]; then echo 4242; fi
        ;;
    "api rate_limit")
        [ -n "${STUB_RATE_RESET_IN:-}" ] || { echo "HTTP 500" >&2; exit 1; }
        echo $(($(cat "$STUB_STATE/clock") + STUB_RATE_RESET_IN))
        ;;
    "run watch") exit "${STUB_WATCH_STATUS:-0}" ;;
    "run download")
        while [ "$#" -gt 0 ]; do
            if [ "$1" = --dir ]; then
                touch "$2/gate.log"
                mkdir -p "$2/build"
                printf 'GATE | BLOCKING | generate build test | exit %-3s | x\n' "${STUB_BLOCKING_EXIT:-0}" \
                    > "$2/build/gate-summary.txt"
            fi
            shift
        done
        ;;
    "run view")
        fails=$(cat "$STUB_STATE/view-fails" 2> /dev/null || echo 0)
        if [ "$fails" -lt "${STUB_VIEW_FAILS:-0}" ]; then
            echo $((fails + 1)) > "$STUB_STATE/view-fails"
            echo "Post https://api.github.com/graphql: net/http: request canceled (Client.Timeout exceeded)" >&2
            exit 1
        fi
        echo "${STUB_STATUS:-completed} ${STUB_CONCLUSION-success}"
        ;;
esac
EOF
cat > "$work/bin/launchctl" << 'EOF'
#!/bin/bash
echo /launchd/agent.sock
EOF
# Fake clock: `date +%s` reads $STUB_STATE/clock, `sleep N` logs N and moves the clock N seconds on.
cat > "$work/bin/date" << 'EOF'
#!/bin/bash
if [ "$*" = +%s ]; then cat "$STUB_STATE/clock"; else exec /bin/date "$@"; fi
EOF
cat > "$work/bin/sleep" << 'EOF'
#!/bin/bash
echo "$1" >> "$STUB_STATE/sleeps"
echo $(($(cat "$STUB_STATE/clock") + $1)) > "$STUB_STATE/clock"
EOF
chmod +x "$work/bin/git" "$work/bin/gh" "$work/bin/launchctl" "$work/bin/date" "$work/bin/sleep"

failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }
run() { # <args...>: runs gate-remote.sh with the stubs; status in $status, output in $work/out
    : > "$STUB_LOG"
    rm -rf "${STUB_STATE:?}"
    mkdir -p "$STUB_STATE"
    echo 1000000 > "$STUB_STATE/clock"
    (cd "$work" && PATH="$work/bin:$PATH" \
        KITE_GATE_WATCH_TRIES=3 KITE_GATE_WATCH_INTERVAL=0 \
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
check "watches the run" calls_have "gh run watch 4242"
check "downloads gate-log into the dir" calls_have "gh run download 4242 --name gate-log --dir $work/logs"
check "the log is in the dir" test -f "$work/logs/gate.log"
check "prints the conclusion" grep -qF "conclusion: success" "$work/out"
STUB_BLOCKING_EXIT=2 run ci1-smoke.v2 "$work/logs"
expect_status 1 "a green run whose blocking step failed exits 1"
check "says the blocking step did not pass" grep -qF "its blocking step did not pass" "$work/out"

SSH_AUTH_SOCK=/own/agent.sock run ci1-smoke
check "keeps SSH_AUTH_SOCK when set" calls_have "SSH_AUTH_SOCK=/own/agent.sock"
check "default log dir is build/gate/<task>" calls_have "--dir build/gate/ci1-smoke"

STUB_WATCH_STATUS=1 STUB_CONCLUSION=failure run ci1-smoke
expect_status 1 "a failed run exits 1"
check "a failed run still downloads the log" calls_have "gh run download 4242"
check "a failed run prints the conclusion" grep -qF "conclusion: failure" "$work/out"

STUB_CONCLUSION="" run ci1-smoke
expect_status 1 "an empty conclusion exits 1"
check "an empty conclusion says why" grep -qF "completed without a conclusion" "$work/out"

STUB_CONCLUSION=cancelled run ci1-smoke
expect_status 1 "a cancelled run exits 1"
check "a cancelled run says why" grep -qF "was cancelled" "$work/out"

STUB_CONCLUSION=timed_out run ci1-smoke
expect_status 1 "a timed-out run exits 1"

STUB_WATCH_STATUS=1 STUB_VIEW_FAILS=2 run ci1-smoke
expect_status 0 "an API timeout while watching, then success, exits 0"
check "the API timeout is retried" bash -c "[ \$(grep -c 'gh run watch 4242' '$STUB_LOG') -eq 3 ]"
check "the retry is reported" grep -qF "failed (try 1 of 3), retrying" "$work/out"

STUB_WATCH_STATUS=1 STUB_VIEW_FAILS=9 run ci1-smoke
expect_status 1 "API errors past the watch limit exit 1"
check "no conclusion is read from API errors" bash -c "! grep -qF 'conclusion:' '$work/out'"

STUB_STATUS=in_progress STUB_CONCLUSION="" run ci1-smoke
expect_status 1 "a run that never completes exits 1"

STUB_OLD_RUNS="4100 4000" STUB_CONCLUSION=success run ci1-smoke
expect_status 0 "older runs of the same commit are ignored"
check "watches the new run, not an older one" bash -c "grep -qF 'gh run watch 4242' '$STUB_LOG' \
    && ! grep -qE 'gh run (watch|view|download) 4(1|0)00' '$STUB_LOG'"

STUB_OLD_RUNS="4100" STUB_NO_RUN=1 run ci1-smoke
expect_status 1 "only an older run of the same commit exits 1"
check "never watches the older run" bash -c "! grep -qF 'run watch' '$STUB_LOG'"

STUB_NO_RUN=1 run ci1-smoke
expect_status 1 "a run that never appears exits 1"
check "no watch without a run" bash -c "! grep -qF 'run watch' '$STUB_LOG'"

# GATEWAIT: wall-clock wait for the run (fake clock; defaults 900 s timeout, 20 s polls, 300 s longest rate wait).
elapsed() { echo $(($(cat "$STUB_STATE/clock") - 1000000)); }
polls() { cat "$STUB_STATE/polls"; }
STUB_RUN_AFTER_POLLS=40 run ci1-smoke
expect_status 0 "a run that appears after 40 polls (800 s) is found with the defaults"
check "polls every 20 s by default" bash -c "[ \$(sort -u '$STUB_STATE/sleeps' | head -n 1) = 20 ]"
check "watches that run" calls_have "gh run watch 4242"
STUB_RUN_AFTER_POLLS=100 KITE_GATE_FIND_INTERVAL=5 run ci1-smoke
expect_status 0 "a run that appears after 100 polls (beyond the old 60 tries) is found"
check "it took 100 polls" test "$(polls)" -eq 100

STUB_RATE_LIMIT_POLLS=3 STUB_RATE_RESET_IN=120 run ci1-smoke
expect_status 0 "rate-limit answers, then success, exits 0"
check "a rate limit waits until the reset time" grep -qxF 121 "$STUB_STATE/sleeps"
check "a rate limit is reported" grep -qF "GitHub API rate limit (poll 1), waiting 121s" "$work/out"
check "the rate limit is not read as a missing run" bash -c "! grep -qF 'no new gate.yml run' '$work/out'"
STUB_RATE_LIMIT_POLLS=1 STUB_RATE_RESET_IN=5000 run ci1-smoke
expect_status 0 "a far rate-limit reset, then success, exits 0"
check "the rate-limit wait is capped" grep -qxF 300 "$STUB_STATE/sleeps"
STUB_RATE_LIMIT_POLLS=3 run ci1-smoke
expect_status 0 "rate limits with an unreadable reset time, then success, exits 0"
check "an unreadable reset time backs off by doubling" \
    bash -c "[ \"\$(head -n 3 '$STUB_STATE/sleeps' | tr '\n' ' ')\" = '40 80 160 ' ]"
STUB_RATE_LIMIT_POLLS=1000 STUB_RATE_RESET_IN=120 run ci1-smoke
expect_status 1 "a rate limit that never lifts exits 1"
check "a lasting rate limit stops at the timeout" test "$(elapsed)" -le 900

STUB_NO_RUN=1 run ci1-smoke
check "a missing run is polled for the whole timeout" bash -c "[ $(elapsed) -ge 880 ] && [ $(elapsed) -le 900 ]"
check "giving up says the run never appeared" grep -qF "no new gate.yml run for" "$work/out"
check "giving up prints the gh run list command" grep -qF \
    "gh run list --workflow gate.yml --branch gate/ci1-smoke --commit 0123456789abcdef0123456789abcdef01234567" "$work/out"
check "giving up is not a pass" bash -c "! grep -qF 'conclusion:' '$work/out'"
STUB_NO_RUN=1 KITE_GATE_FIND_TIMEOUT=60 run ci1-smoke
expect_status 1 "KITE_GATE_FIND_TIMEOUT shortens the wait"
check "the shorter wait stops at 60 s" test "$(elapsed)" -le 60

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
