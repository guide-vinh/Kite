#!/bin/bash
# Self-test of scripts/check-evidence-size.sh, scripts/clean-evidence.sh and their place in the post-merge and pre-push hooks (`make
# test-ci-scripts`). Uses a throwaway git repository in a temp dir; no build, no network.
# Exit status: 0 if every case passes, 1 otherwise.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-check-evidence-size: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
failures=0
check() { # <name> <condition command...>
    local name=$1
    shift
    if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=$((failures + 1)); fi
}
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 LC_ALL=C
unset GIT_DIR GIT_WORK_TREE
repo="$work/Kite"
git init -q -b main "$repo" && cd "$repo" || exit 1
git config user.name QA
git config user.email qa@example.invalid
git config core.hooksPath scripts/git-hooks
git config kite.cleanHook false
mkdir -p scripts/git-hooks
cp "$script_dir"/{check-evidence-size,clean-evidence,clean-merged-start}.sh scripts/
cp "$script_dir/git-hooks/post-merge" "$script_dir/git-hooks/pre-push" scripts/git-hooks/
printf 'build/\ndocs/slp/\n' > .gitignore
git add . && git commit -qm "chore: start"

out="$work/out"
run() { # sets status; output in $out
    scripts/check-evidence-size.sh > "$out" 2>&1
    status=$?
}
big() { mkdir -p "$(dirname "$1")" && mkfile -n "$2" "$1"; } # <path> <size>
silent() { [ "$status" -eq 0 ] && [ ! -s "$out" ]; }
warns() { grep -q "WARNING" "$out"; }
quiet() { ! warns; }

run
check "no evidence folder: silent" silent
git config kite.evidenceLimitMB 5
big "docs/slp/handoff/work/task a/runs/shot 1.png" 3m
big docs/slp/handoff/work/task-b/report.txt 9m
run
check "under the limit, text files not counted: silent" silent
big build/hosted/run1/log.txt 4m
big build/evidence/old/x.PNG 1m
run
check "over the limit: status 1" [ "$status" -eq 1 ]
check "over the limit: the total" grep -q "take 8 MB, the limit is 5 MB" "$out"
check "over the limit: a folder with a space" grep -q "3 MB  docs/slp/handoff/work/task a$" "$out"
check "over the limit: largest first" sh -c "sed -n 2p '$out' | grep -q 'build/hosted/run1$'"
check "nothing deleted" [ -f "docs/slp/handoff/work/task a/runs/shot 1.png" ]

git checkout -q -b side && git commit -q --allow-empty -m "chore: side" && git checkout -q main
git merge -q --ff-only side > "$out" 2>&1
status=$?
check "post-merge: warns" warns
check "post-merge: the merge succeeds" [ "$status" -eq 0 ]
git init -q --bare "$work/remote.git" && git remote add origin "$work/remote.git"
git push -q origin main > "$out" 2>&1
status=$?
check "pre-push of main: warns" warns
check "pre-push of main: the push succeeds" [ "$status" -eq 0 ]
git push -q origin main:refs/heads/gate/x > "$out" 2>&1
check "pre-push of another ref: no warning" quiet
git worktree add -q "$work/linked" side
(cd "$work/linked" && scripts/check-evidence-size.sh) > "$out" 2>&1
check "from a worktree: measures the main checkout" warns
git config kite.evidenceLimitMB lots
run
check "a bad limit: status 2" [ "$status" -eq 2 ]
git config kite.evidenceLimitMB 5
git config kite.evidenceHook false
run
check "switched off: silent" silent

git config --unset kite.evidenceHook

# Finished work: older than the latest release.
clean() { scripts/clean-evidence.sh "$@" > "$out" 2>&1; }
gone() { [ ! -e "$1" ]; }
work_dir=docs/slp/handoff/work
shot="$work_dir/task a/runs/shot 1.png"
clean
check "clean: no release tag, nothing deleted" [ -f "$shot" ]
big "$work_dir/kept/a.png" 1k && touch "$work_dir/kept/KEEP"
big "$work_dir/side/a.png" 1k # the branch side exists
big build/evidence/site/a.png 1k
mkdir -p "$work/outside" && big "$work/outside/a.png" 1k && ln -s "$work/outside" "$work_dir/link"
find docs/slp build "$work/outside" -exec touch -h -t 202001010000 {} +
big "$work_dir/running/new.png" 1k
big "$work_dir/running/old.png" 1k && touch -t 202001010000 "$work_dir/running/old.png"
touch -t 203001010000 "$work_dir/running/new.png"
git tag v0.0.1
clean -n
check "clean -n: names the folder" grep -q "task a: 1 images" "$out"
check "clean -n: deletes nothing" [ -f "$shot" ]
git commit -q --allow-empty -m "chore: next" && git push -q origin main > "$out" 2>&1
status=$?
check "clean in the pre-push of main: the push succeeds" [ "$status" -eq 0 ]
check "clean: finished images gone" gone "$shot"
check "clean: evidence images gone, any case" gone build/evidence/old/x.PNG
check "clean: a downloaded run gone" gone build/hosted/run1
check "clean: the report stays" [ -f "$work_dir/task-b/report.txt" ]
check "clean: KEEP stays" [ -f "$work_dir/kept/a.png" ]
check "clean: unmerged work stays" [ -f "$work_dir/side/a.png" ]
check "clean: running work stays, old files too" [ -f "$work_dir/running/old.png" ]
check "clean: the website's images stay" [ -f build/evidence/site/a.png ]
check "clean: a link is not followed" [ -f "$work/outside/a.png" ]
check "clean: logged" grep -q "task a: 1 images" build/logs/clean-evidence.log

if command -v shellcheck > /dev/null; then
    check "shellcheck" shellcheck "$script_dir/check-evidence-size.sh" "$script_dir/clean-evidence.sh" \
        "$script_dir/test-check-evidence-size.sh"
fi
[ "$failures" -eq 0 ]
