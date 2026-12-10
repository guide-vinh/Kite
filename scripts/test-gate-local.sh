#!/bin/bash
# Self-test of scripts/gate-local.sh, scripts/pre-push-gate.sh and scripts/git-hooks/pre-push (`make test-ci-scripts`,
# part of `make test`). Uses a throwaway git repository in a temp dir (global and system git config off) and a stub
# gate; no build, no network. gate-local: bad usage and a ref that is not a commit exit 2 without a record; a passing
# gate runs in a detached worktree of that commit, in its own session, holding a heavy slot, writes the log and the
# record ("exit: 0", the summary), then removes the worktree and its DerivedData and releases the slot; a failing gate
# exits with its status and records it; a given log dir is used; a relative log dir is made absolute (the summary
# reaches the record); the whole run holds the shared heavy-build lock (scripts/heavy-lock.sh, a temp path here, never
# the real one), the gate sees it held, and a busy shared lock makes it wait, then exit 75 without a gate; inside the
# shared lock only heavy.lock is a slot; without it (KITE_HEAVY_LOCK=0), with both slots taken it waits, then takes the
# one freed; a leftover worktree of the same commit is replaced; SSH_AUTH_SOCK comes from launchctl when unset.
# pre-push-gate: a push to main passes only with a passing record of that sha; a failing record, a record of another
# sha, or none refuses it; other refs and deletions pass; one bad line among several refuses. A release commit that
# changes only project.yml's version and build lines passes on its parent's record; any other change since refuses.
# Every new commit also needs a handover record (handover-record.py): docs-only, release and plain merge commits are
# exempt; a record covers only what lies after its base. The hook wrapper passes
# everything until kite.gateHook is true. Runs shellcheck on the scripts when it is installed.
# Exit status: 0 if every case passes, 1 otherwise.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-gate-local: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }
check() { # <name> <condition command...>
    local name=$1
    shift
    if "$@"; then pass "$name"; else fail "$name"; fi
}
expect_status() { # <expected> <name>
    if [ "$status" -eq "$1" ]; then pass "$2"; else fail "$2" "exit $status, expected $1"; fi
}

export HOME="$work/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 LC_ALL=C
unset GIT_DIR GIT_WORK_TREE
mkdir -p "$HOME" "$work/bin"
cat > "$work/bin/launchctl" << 'EOF'
#!/bin/bash
echo /launchd/agent.sock
EOF
chmod +x "$work/bin/launchctl"
export PATH="$work/bin:$PATH"

repo="$work/repo"
build="$work/build"
mkdir -p "$repo/scripts/git-hooks"
cp "$script_dir/gate-local.sh" "$script_dir/pre-push-gate.sh" "$script_dir/gate-record.sh" \
    "$script_dir/handover-record.py" "$script_dir/heavy-lock.sh" "$repo/scripts/"
cp "$script_dir/git-hooks/pre-push" "$repo/scripts/git-hooks/"
# The stub gate: records where and how it ran, writes a summary and exits STUB_GATE_STATUS.
cat > "$repo/scripts/gate.sh" << 'EOF'
#!/bin/bash
pwd -P > "$STUB_OUT/cwd"
git rev-parse HEAD > "$STUB_OUT/head"
python3 -I -c 'import os; p = os.getppid(); print(os.getsid(p) == p)' > "$STUB_OUT/session-leader"
cat "$KITE_GATE_BUILD_DIR"/heavy.lock*/owner > "$STUB_OUT/slots" 2> /dev/null
cat "$HEAVY_LOCK_PATH/owner" > "$STUB_OUT/shared" 2> /dev/null
echo "${HEAVY_LOCK_HELD:-}" > "$STUB_OUT/held"
echo "$SSH_AUTH_SOCK" > "$STUB_OUT/agent"
mkdir -p "$(scripts/derived-data-path.sh)"
echo "stub gate output"
echo "GATE | BLOCKING | generate build test | exit ${STUB_GATE_STATUS:-0} | stub" > "$GATE_SUMMARY"
exit "${STUB_GATE_STATUS:-0}"
EOF
cat > "$repo/scripts/derived-data-path.sh" << 'EOF'
#!/bin/bash
root=$(cd "${1:-$(dirname "${BASH_SOURCE[0]}")/..}" && pwd -P)
printf '%s/dd/%s\n' "$HOME" "$(basename "$root")"
EOF
chmod +x "$repo/scripts/"*.sh "$repo/scripts/git-hooks/pre-push"
git -C "$repo" init --quiet
git -C "$repo" -c user.name=Test -c user.email=test@example.invalid commit --quiet --allow-empty -m start
start=$(git -C "$repo" rev-parse HEAD) # what the remote's main has
git -C "$repo" add scripts
git -C "$repo" -c user.name=Test -c user.email=test@example.invalid commit --quiet -m one
sha=$(git -C "$repo" rev-parse HEAD)
export KITE_GATE_BUILD_DIR="$build" KITE_GATE_LOCK_INTERVAL=1 STUB_OUT="$work/out"
# The shared heavy-build lock: a temp path only (the real one may be held by the other project).
unset HEAVY_LOCK_HELD KITE_HEAVY_LOCK KITE_GATE_LOCAL_LOCKED
shared="$work/cache/heavy-build.lock"
export HEAVY_LOCK_PATH=$shared HEAVY_LOCK_INTERVAL=1
mkdir -p "$STUB_OUT"

gate() { # <args...>: runs gate-local.sh in the repo; status in $status, output in $work/stdout
    (cd "$repo" && scripts/gate-local.sh "$@") > "$work/stdout" 2>&1 < /dev/null
    status=$?
}
record="$build/gate-results/$sha.txt"

gate
expect_status 2 "no arguments exits 2"
gate a b c
expect_status 2 "three arguments exits 2"
gate no-such-ref
expect_status 2 "a ref that is not a commit exits 2"
check "no record without a gate" test ! -e "$build/gate-results/$sha.txt"

unset SSH_AUTH_SOCK
gate HEAD
expect_status 0 "a passing gate exits 0"
check "runs in the commit's worktree" grep -qxF "$build/gate-local/$sha" "$STUB_OUT/cwd"
check "the worktree is at the commit" grep -qxF "$sha" "$STUB_OUT/head"
check "runs in its own session" grep -qxF True "$STUB_OUT/session-leader"
check "holds a heavy slot while it runs" grep -qF "gate-local ${sha:0:12} pid" "$STUB_OUT/slots"
check "holds the shared lock while it runs" grep -qE "^kite [0-9]+ [^ ]+ gate-local ${sha:0:12} \(HEAD\)$" "$STUB_OUT/shared"
check "the gate sees the shared lock held" grep -qxF "$shared" "$STUB_OUT/held"
check "SSH_AUTH_SOCK from launchctl when unset" grep -qxF /launchd/agent.sock "$STUB_OUT/agent"
check "the record names the sha" grep -qxF "sha: $sha" "$record"
check "the record has exit 0" grep -qxF "exit: 0" "$record"
check "the record has the ref" grep -qxF "ref: HEAD" "$record"
check "the record has the summary" grep -qF "GATE | BLOCKING | generate build test | exit 0" "$record"
check "the log is kept" grep -qxF "stub gate output" "$build/gate-results/$sha/gate.log"
check "the worktree is removed" test ! -e "$build/gate-local/$sha"
check "git forgets the worktree" bash -c "! git -C '$repo' worktree list | grep -qF gate-local"
check "its DerivedData is removed" test ! -e "$HOME/dd/$sha"
check "the slot is released" test ! -e "$build/heavy.lock"
check "the shared lock is released" test ! -e "$shared"

STUB_GATE_STATUS=3 gate "$sha" "$work/logs"
expect_status 3 "a failing gate exits with its status"
check "the record has the failing exit" grep -qxF "exit: 3" "$record"
check "a given log dir is used" grep -qxF "stub gate output" "$work/logs/gate.log"
check "the record points at that log" grep -qxF "log: $work/logs/gate.log" "$record"
check "cleaned up after a failure" test ! -e "$build/gate-local/$sha" -a ! -e "$build/heavy.lock"

STUB_GATE_STATUS=0 gate HEAD rel-logs
expect_status 0 "a relative log dir passes"
check "a relative log dir is taken from the caller's directory" grep -qxF "stub gate output" "$repo/rel-logs/gate.log"
check "the summary lands there too" test -s "$repo/rel-logs/gate-summary.txt"
check "the record has the summary with a relative log dir" grep -qF "GATE | BLOCKING | generate build test | exit 0" "$record"
check "the record's log path is absolute" grep -qxF "log: $repo/rel-logs/gate.log" "$record"
rm -rf "${repo:?}/rel-logs"

# The shared lock held by a live process of the other project: the gate waits, then gives up without running.
sleep 30 &
holder=$!
mkdir -p "$shared" && echo "probe $holder 2026-12-10T00:00:00Z other build" > "$shared/owner"
rm -f "$STUB_OUT/cwd"
HEAVY_LOCK_TIMEOUT=2 gate HEAD
expect_status 75 "a busy shared lock makes it exit 75 after the wait"
check "says whom it waited for" grep -qF "owner: probe $holder" "$work/stdout"
check "no gate ran without the shared lock" test ! -e "$STUB_OUT/cwd"
check "the other project's lock is left alone" grep -qF "probe $holder" "$shared/owner"
(sleep 2 && rm -rf "$shared") &
gate HEAD
wait $!
expect_status 0 "gates once the shared lock is freed"
kill "$holder" 2> /dev/null
wait "$holder" 2> /dev/null

# Inside the shared lock only heavy.lock is a slot: a free heavy.lock.2 is not taken.
mkdir -p "$build/heavy.lock" && echo other > "$build/heavy.lock/owner"
(sleep 2 && rm -rf "$build/heavy.lock") &
gate HEAD
wait $!
expect_status 0 "inside the shared lock it waits for heavy.lock"
check "says it waits for heavy.lock only" grep -qF "no heavy slot is free ($build/heavy.lock)" "$work/stdout"
check "took heavy.lock" grep -qF "took $build/heavy.lock" "$work/stdout"
check "never took heavy.lock.2" bash -c "! grep -qF 'heavy.lock.2' '$work/stdout'"

mkdir -p "$build/heavy.lock" "$build/heavy.lock.2"
echo other > "$build/heavy.lock/owner"
echo other > "$build/heavy.lock.2/owner"
(sleep 2 && rm -rf "$build/heavy.lock.2") &
KITE_HEAVY_LOCK=0 gate HEAD
wait $!
expect_status 0 "without the shared lock it waits for one of two slots"
check "says it waits" grep -qF "no heavy slot is free ($build/heavy.lock $build/heavy.lock.2)" "$work/stdout"
check "took the freed slot" grep -qF "took $build/heavy.lock.2" "$work/stdout"
check "leaves the other owner's slot" grep -qxF other "$build/heavy.lock/owner"
check "KITE_HEAVY_LOCK=0 takes no shared lock" test ! -s "$STUB_OUT/shared"
rm -rf "$build/heavy.lock"

git -C "$repo" worktree add --detach --quiet "$build/gate-local/$sha" "$sha"
gate HEAD
expect_status 0 "replaces a leftover worktree of the same commit"
check "no worktree left after it" test ! -e "$build/gate-local/$sha"

# pre-push-gate.sh: stdin lines "<local ref> <local sha> <remote ref> <remote sha>".
zero=0000000000000000000000000000000000000000
other=1111111111111111111111111111111111111111
guard() { # <stdin text>: runs the guard; status in $status
    (cd "$repo" && printf '%s\n' "$1" | scripts/pre-push-gate.sh) > "$work/stdout" 2>&1
    status=$?
}
handover() { # <sha> <base> [<exit>]: writes a handover record
    mkdir -p "$build/handover-results"
    printf 'sha: %s\nbase: %s\nexit: %s\nrows:\nexit: 0\n' "$1" "$2" "${3:-0}" > "$build/handover-results/$1.txt"
}
printf 'sha: %s\nexit: 0\n' "$sha" > "$record"
guard "refs/heads/main $sha refs/heads/main $start"
expect_status 1 "main with a gate record but no handover record is refused"
check "names the commit that was not handed over" grep -qF "${sha:0:12} (one) has no passing handover record" "$work/stdout"
check "says how to hand over" grep -qF "scripts/handover-check.sh" "$work/stdout"
check "names the same bypass" grep -qF "git push --no-verify" "$work/stdout"
handover "$sha" "$start" 1
guard "refs/heads/main $sha refs/heads/main $start"
expect_status 1 "a failing handover record is refused, whatever its rows say"
handover "$sha" "$sha"
guard "refs/heads/main $sha refs/heads/main $start"
expect_status 1 "a handover record whose base is the commit itself is refused"
handover "$sha" "$start"
guard "refs/heads/main $sha refs/heads/main $start"
expect_status 0 "main with a gate record and a handover record is pushed"
guard "refs/heads/main $sha refs/heads/main $zero"
expect_status 1 "without a remote main the commits before the handover's base are not covered"
guard "refs/heads/main $other refs/heads/main $sha"
expect_status 1 "main without a record is refused"
check "says how to gate" grep -qF "scripts/gate-local.sh $other" "$work/stdout"
check "names the bypass" grep -qF "git push --no-verify" "$work/stdout"
printf 'sha: %s\nexit: 1\n' "$sha" > "$record"
guard "refs/heads/main $sha refs/heads/main $start"
expect_status 1 "main with a failing record is refused"
printf 'sha: %s\nexit: 0\n' "$other" > "$record"
guard "refs/heads/main $sha refs/heads/main $start"
expect_status 1 "a record of another sha is refused"
guard "HEAD $other refs/heads/gate/task $zero"
expect_status 0 "gate/* passes without a record"
guard "refs/heads/feature $other refs/heads/feature $zero"
expect_status 0 "other branches pass"
guard "(delete) $zero refs/heads/main $sha"
expect_status 0 "a deletion passes"
printf 'sha: %s\nexit: 0\n' "$sha" > "$record"
guard "refs/heads/x $other refs/heads/gate/x $zero
refs/heads/main $other refs/heads/main $sha"
expect_status 1 "one refused line among several refuses the push"

# The release-commit rule (scripts/gate-record.sh): the parent's record covers a version/build-only project.yml commit.
commit_repo() { # <message>
    git -C "$repo" -c user.name=Test -c user.email=test@example.invalid commit --quiet -am "$1"
}
git -C "$repo" checkout --quiet -b release "$sha"
printf 'settings:\n  MARKETING_VERSION: "0.1.0"\n  CURRENT_PROJECT_VERSION: "2"\n  OTHER: "a"\n' > "$repo/project.yml"
git -C "$repo" add project.yml && commit_repo "project"
base=$(git -C "$repo" rev-parse HEAD)
printf 'sha: %s\nexit: 0\n' "$base" > "$build/gate-results/$base.txt"
handover "$base" "$sha"
sed -i '' 's/"0.1.0"/"0.1.1"/; s/"2"/"3"/' "$repo/project.yml" && commit_repo "chore(release): Kite 0.1.1 (build 3)"
release=$(git -C "$repo" rev-parse HEAD)
guard "refs/heads/main $release refs/heads/main $start"
expect_status 0 "a version/build-only release commit passes on its parent's record"
check "it says only release bookkeeping changed" grep -qF "only release bookkeeping" "$work/stdout"
sed -i '' 's/OTHER: "a"/OTHER: "b"/' "$repo/project.yml" && commit_repo "other setting"
changed=$(git -C "$repo" rev-parse HEAD)
guard "refs/heads/main $changed refs/heads/main $start"
expect_status 1 "another project.yml change since the record is refused"
check "that refusal names project.yml" grep -qF "project.yml changed beyond" "$work/stdout"
git -C "$repo" reset --quiet --hard "$release"
echo code > "$repo/code.swift" && git -C "$repo" add code.swift && commit_repo "code"
code=$(git -C "$repo" rev-parse HEAD)
guard "refs/heads/main $code refs/heads/main $start"
expect_status 1 "a code change after the gated commit is refused"

# handover-record.py on the same history: what needs a record of its own.
covered() { # <commit> [<remote>]
    (cd "$repo" && python3 -I scripts/handover-record.py "$repo" "$1" "${2:-$start}") > "$work/stdout" 2>&1
    status=$?
}
covered "$code"
expect_status 1 "a code commit without a record is not covered"
handover "$code" "$release"
covered "$code"
expect_status 0 "a record covers its commit, the records before it cover the rest"
rm "$build/handover-results/$base.txt"
covered "$code"
expect_status 1 "a record does not cover what lies before its base"
check "that commit is named" grep -qF "${base:0:12} (project)" "$work/stdout"
handover "$base" "$sha"
mkdir -p "$repo/docs" && echo text > "$repo/docs/a.md" && echo text > "$repo/README.md"
git -C "$repo" add docs README.md && commit_repo "docs"
docs=$(git -C "$repo" rev-parse HEAD)
covered "$docs"
expect_status 0 "a docs-only commit needs no record"
check "and is called that" grep -qF "${docs:0:12} docs only" "$work/stdout"
git -C "$repo" mv code.swift docs/code.swift && commit_repo "move code"
covered "$(git -C "$repo" rev-parse HEAD)"
expect_status 1 "code moved into docs/ is no docs-only commit"
git -C "$repo" checkout --quiet -b side "$code"
echo side > "$repo/side.swift" && git -C "$repo" add side.swift && commit_repo "side"
side=$(git -C "$repo" rev-parse HEAD)
merge() { # [<option>]
    git -C "$repo" -c user.name=Test -c user.email=test@example.invalid merge --quiet --no-ff "$@" -m merge "$docs"
}
merge
covered "$(git -C "$repo" rev-parse HEAD)"
expect_status 1 "a merge is not covered while one of its parents is not"
handover "$side" "$code"
covered "$(git -C "$repo" rev-parse HEAD)"
expect_status 0 "a plain merge of covered commits needs no record"
git -C "$repo" reset --quiet --hard "$side" && merge --no-commit
echo more >> "$repo/side.swift" && commit_repo "merge with an edit"
covered "$(git -C "$repo" rev-parse HEAD)"
expect_status 1 "a merge that changes something itself is not covered"
git -C "$repo" checkout --quiet --detach "$sha"

hook() { # <stdin text>: runs the installed hook wrapper; status in $status
    (cd "$repo" && printf '%s\n' "$1" | scripts/git-hooks/pre-push origin url) > "$work/stdout" 2>&1
    status=$?
}
hook "refs/heads/main $other refs/heads/main $sha"
expect_status 0 "the hook passes everything until install-gate-hook"
git -C "$repo" config kite.gateHook true
hook "refs/heads/main $other refs/heads/main $sha"
expect_status 1 "the installed hook refuses an ungated main"
hook "refs/heads/main $sha refs/heads/main $start"
expect_status 0 "the installed hook passes a gated main"

if command -v shellcheck > /dev/null 2>&1; then
    if shellcheck "$script_dir/gate-local.sh" "$script_dir/pre-push-gate.sh" "$script_dir/git-hooks/pre-push" \
        "$script_dir/test-gate-local.sh"; then
        pass "shellcheck"
    else
        fail "shellcheck"
    fi
fi

if [ "$failures" -eq 0 ]; then echo "test-gate-local: all cases passed"; else echo "test-gate-local: $failures failed"; fi
[ "$failures" -eq 0 ]
