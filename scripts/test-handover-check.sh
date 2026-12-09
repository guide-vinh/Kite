#!/bin/bash
# Self-test of scripts/handover-check.sh (`make test-handover`, part of `make test`). Uses a throwaway git repository in a
# temp dir (global and system git config off) and a stub gh that serves runs from a folder; no build, no network.
# One good hand-over passes every id; its sources hold what each code rule must let through. Then each case breaks one
# thing and expects exactly the ids it names to FAIL and every other id not to. The last cases check that the checklist,
# the template and the script name the same ids.
# Exit status: 0 if every case passes, 1 otherwise.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-handover-check: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }

export HOME="$work/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 LC_ALL=C.UTF-8
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.invalid GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.invalid
export KITE_GATE_BUILD_DIR="$work/build" KITE_HANDOVER_TRANSCRIPTS="$work/transcripts" STUB_RUNS="$work/runs"
unset GIT_DIR GIT_WORK_TREE MAKEFLAGS MAKELEVEL
repo="$work/repo" task="$work/task"
mkdir -p "$HOME" "$work/bin" "$work/transcripts" "$task" "$repo"
# gh run view <id> ... | gh run download <id> --name <name> --dir <dir>
cat > "$work/bin/gh" << 'STUB'
#!/bin/bash
[ -d "$STUB_RUNS/$3" ] || { echo "run $3 not found" >&2; exit 1; }
case "$2" in
    view) cat "$STUB_RUNS/$3/view.json" ;;
    download) [ -d "$STUB_RUNS/$3/evidence" ] || { echo "no artifact" >&2; exit 1; }; cp -R "$STUB_RUNS/$3/evidence" "$7" ;;
    *) exit 1 ;;
esac
STUB
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH"

put() { mkdir -p "$(dirname "$repo/$1")" && cat > "$repo/$1"; }
trailers=$'Co-Authored-By: Claude Test <noreply@anthropic.com>\nClaude-Session: https://claude.ai/code/session_test'
commit() { # [<message>]
    git -C "$repo" add . && git -C "$repo" commit --quiet -m "${1:-fix(tree): a change}

$trailers"
}

# ---- the base: old debt in App/Old.swift, a standard list of three rows
git -C "$repo" init --quiet -b main
printf 'test-app-sources:\n\t@test ! -e App/Loose.swift || { echo "App/Loose.swift is in no feature folder"; exit 1; }\n' | put Makefile
printf 'packages:\n  Own:\n    path: Packages/Own\n' | put project.yml
printf 'PART1="DT.one"\nPART2="C D"\n' | put scripts/live-check/idle-window.sh
printf 'steps/tree/h1-drop.steps\n' | put scripts/live-check/audit3/hosted-steps.txt
printf '{"strings": {"tree.title": {}, "tree.count %%lld": {}}}\n' | put App/Resources/Localizable.xcstrings
echo spec | put docs/spec/02-functional.md
{
    echo 'struct Old { let value = list.first!'
    echo '    func long() {'
    for _ in $(seq 45); do echo '        work()'; done
    echo '    }'
    for _ in $(seq 260); do echo '    // filler'; done
    echo '}'
    echo 'struct OldToo {}'
} | put App/Old.swift
commit "feat(app): base"
base=$(git -C "$repo" rev-parse HEAD)

# ---- the good task: everything the code rules must let through
git -C "$repo" checkout --quiet -b task
put App/Views/Good.swift << 'SWIFT'
import SwiftUI

/// Says "print(x!)" and try! in a comment only.
struct Good: View {
    var body: some View {
        Text("tree.title")
        Text("tree.count \(count(of: items))")
        Text(verbatim: name)
        Button("tree.title") { printer.print(a != b, !flag) }
            .keyboardShortcut(keymap.shortcut(for: .save))
            .keyboardShortcut(.defaultAction)
    }

    static let sharedSpace = "print( as! fatalError( x! /usr/bin/env"

    func load() {
        // A missing file is an empty list.
        let data = try? read()
        guard data == nil else { fatalError("unreachable") } // the enum has no other case
        button.keyEquivalent = "\r"
        alert.messageText = String(localized: "tree.title")
    }
}

private struct Helper {}
extension Good {}
SWIFT
sed -i '' 's|^    // filler$|    // note|' "$repo/App/Old.swift" # touches the old file without making it longer
echo '@Test func dropWorks() {}' | put AppTests/GoodTests.swift
echo 'spec, FR-TREE-1' | put docs/spec/02-functional.md
echo '# A decision' | put docs/decisions/2026-12/2026-12-09-good.md
commit
good=$(git -C "$repo" rev-parse HEAD)

run() { # <id> <commit> <minute> <row=result>...: a run of step files (names with /) or standard rows
    local folder="$STUB_RUNS/$1" sha=$2 minute=$3 row name result part check
    shift 3
    mkdir -p "$folder/evidence"
    printf '{"headSha": "%s", "createdAt": "2026-12-09T10:%s:00Z", "status": "completed"}\n' "$sha" "$minute" > "$folder/view.json"
    for row in "$@"; do
        name=${row%%=*} result=${row#*=} part=2-rest check=${row%%=*}
        case "$name" in */*) part="a3-${name//\//-}" check=A3.script ;; esac
        mkdir -p "$folder/evidence/$part"
        printf '%s\t%s\t%s\n' "$part" "$check" "$name" >> "$folder/evidence/requested.txt"
        [ "$result" = missing ] || echo "$result | $check | title | detail" >> "$folder/evidence/$part/results.txt"
        echo image > "$folder/evidence/$part/shot.png"
    done
}

gate() { printf 'sha: %s\nexit: %s\n' "$1" "${2:-0}" > "$work/build/gate-results/$1.txt"; }

prepare() { # the records, runs and documents of a good hand-over of the current commit
    sha=$(git -C "$repo" rev-parse HEAD)
    rm -rf "$work/build" "$STUB_RUNS"
    mkdir -p "$work/build/gate-results"
    gate "$sha"
    run 1000001 "$sha" 10 tree/h1-drop=PASS
    run 1000002 "$sha" 20 DT.one=PASS C=PASS D=PASS
    run 1000003 "$base" 30 tree/h1-drop=FAIL
    printf '%s\n' '{"timestamp":"2026-12-09T09","message":{"id":"a","usage":{"input_tokens":1}}}' \
        '{"timestamp":"2026-12-09T09","message":{"id":"a","usage":{"input_tokens":1000000,"cache_read_input_tokens":1000000}}}' \
        > "$work/transcripts/agent-test.jsonl"
    echo "Test dropWorks() recorded an issue" > "$task/control.log"
    cat > "$task/BRIEF.md" << 'TEXT'
PO: "files dropped on the tree do not show".
Report at 2M tokens, hard cap 3M.
Paths: App/ AppTests/ docs/ scripts/ Packages/ project.yml
TEXT
    cat > "$task/HANDBACK.md" << TEXT
Tip: ${sha:0:10}
Transcript: agent-test
Run: fix 1000001
Run: std 1000002
Control: control 1000003

H22: [control:tree/h1-drop] [control.log:dropWorks]
H24: "files dropped on the tree do not show" now: they show within one second
H25: tree: done [fix:tree/h1-drop]; editor, tab strip, terminal, Chat, Welcome, Dock: ruled out, no tree is shown there;
  menu bar, menus, shortcut: ruled out, a drop has no command
H26: Split, Tabs, full screen, second window, relaunch, dark, Vietnamese: done [fix:tree/h1-drop];
  closed, minimised, hidden, keyboard only: ruled out, a drop needs a window
H27: the standard list [std:C] and the tests [AppTests/GoodTests.swift:dropWorks]
H28: [fix:a3-tree-h1-drop/shot.png] defects: none
H29: a drop from the real Finder
H30: kept: nothing was started on this Mac
H31: no new constants, colours or fonts
TEXT
}

start() { git -C "$repo" checkout --quiet -B task "$good" && git -C "$repo" clean -qfd; }
edit() { sed -i '' "$1" "$task/${2:-HANDBACK.md}"; }
judge() { # [<option>...]
    (cd "$repo" && "$script_dir/handover-check.sh" task --work "$task" "$@") > "$work/out" 2>&1
    status=$?
}
expect() { # <name> <ids that FAIL, in order; "" for none> [<text in the output>] : judges the prepared hand-over
    local found wanted=0
    judge
    [ -z "$2" ] || wanted=1
    found=$(sed -n 's/^FAIL  \(H[0-9][0-9]\) .*/\1/p' "$work/out" | paste -sd' ' -)
    if [ "$status" -ne "$wanted" ] || [ "$found" != "$2" ]; then
        fail "$1" "exit $status, FAIL: $found"
        grep -A2 '^FAIL\|Error' "$work/out" | head -12
    elif [ -n "${3:-}" ] && ! grep -qF -- "$3" "$work/out"; then
        fail "$1" "no '$3'"
        grep -A2 '^FAIL' "$work/out" | head -6
    else
        pass "$1"
    fi
}
code() { # <name> <ids> <text> <path>: a branch that also adds the file on stdin
    start && put "$4" && commit && prepare
    expect "$1" "$2" "$3"
}

# ---- every id passes
start && prepare
expect "a good hand-over is accepted" "" "verdict: ACCEPTED"
rows=$(grep -cE '^PASS  H[0-9][0-9]' "$work/out")
[ "$rows" -eq 32 ] && pass "each of the 32 ids has a PASS row" || fail "each of the 32 ids has a PASS row" "$rows"
record="$work/build/handover-results/$good.txt"
for line in "sha: $good" "base: $base" "exit: 0"; do
    grep -qxF "$line" "$record" && pass "the record says ${line%%:*}" || fail "the record says $line"
done
grep -qF "H02 App/Old.swift" "$work/out" && pass "old debt is listed, not failed" || fail "old debt is listed"
[ "$(git -C "$repo" worktree list | wc -l)" -eq 1 ] && pass "the temporary checkout is gone" || fail "the temporary checkout is gone"

# ---- H00 documents
rm "$task/HANDBACK.md" && judge
grep -q '^FAIL  H00' "$work/out" && [ "$status" -eq 1 ] && pass "H00 no hand-back" || fail "H00 no hand-back"
grep -qxF "exit: 1" "$record" && pass "a refusal replaces the record" || fail "a refusal replaces the record"
[ "$(grep -cE '^FAIL  H(19|2[0-9]|3[01]) ' "$work/out")" -eq 13 ] && pass "without answers every id that needs one fails" \
    || fail "without answers every id that needs one fails" "$(grep -oE '^[A-Z/]+ +H(19|2.|3.)' "$work/out" | paste -sd' ' -)"
prepare && edit "s/^Tip: .*/Tip: ${base:0:10}/"
expect "H00 a hand-back about another commit" "H00" "not about this commit"

# ---- H01 to H10: the code
echo 'struct Loose {}' | code "H01 make test-app-sources fails" "H01" "is in no feature folder" App/Loose.swift
{ echo 'struct Big {'; for _ in $(seq 300); do echo '    // line'; done; echo '}'; } \
    | code "H02 a file over 300 lines" "H02" "302 lines" App/Views/Big.swift
start && echo '// one more' >> "$repo/App/Old.swift" && commit && prepare
expect "H02 an old long file that grows" "H02" "App/Old.swift"
{ echo 'struct Long {'; echo '    func run('; echo '        a: Int'; echo '    ) async throws -> Int {'
    for _ in $(seq 37); do echo '        work("}")'; done; echo '    }'; echo '}'; } \
    | code "H03 a function over 40 lines" "H03" "has 41 lines" App/Views/Long.swift
printf 'struct One {}\n\nenum Two {}\n' | code "H04 two types in one file" "H04" "One, Two" App/Views/One.swift
for bad in 'let a = list.first!' 'let a = try! load()' 'let a = b as! Int' 'print(a)' 'fatalError("no")' \
    'static let shared = Bad()' '// TODO: finish' 'let a = "\(b!)"'; do
    printf 'struct Bad {\n    %s\n}\n' "$bad" | code "H05 $bad" "H05" "App/Views/Bad.swift:2" App/Views/Bad.swift
done
for bad in /Users/someone/x /opt/homebrew/bin/git /usr/local/bin/git; do
    echo "let path = \"$bad\"" | code "H06 $bad" "H06" "App/Views/Bad.swift:1" App/Views/Bad.swift
done
for bad in 'Text("Hello there")' 'Text("Found \(count) files")' 'alert.messageText = "Hello"' 'String(localized: "tree.other")'; do
    echo "let a = $bad" | code "H07 $bad" "H07" "App/Views/Bad.swift:1" App/Views/Bad.swift
done
echo 'let a = try? load()' | code "H08 try? without a comment" "H08" "try? without" Packages/GitKit/Sources/GitKit/Bad.swift
echo '.package(url: "https://example.invalid/x", exact: "1.0.0")' \
    | code "H09 a remote package in Package.swift" "H09" "a remote package" Packages/GitKit/Package.swift
start && printf '  Other:\n    url: https://example.invalid/x\n' >> "$repo/project.yml" && commit && prepare
expect "H09 a remote package in project.yml" "H09" "project.yml:5"
for bad in '.keyboardShortcut("k")' '.keyboardShortcut(.upArrow)' 'item.keyEquivalent = "k"'; do
    echo "let a = b$bad" | code "H10 $bad" "H10" "a shortcut of its own" App/Views/Bad.swift
done
echo 'let a = b.keyboardShortcut("k")' | code "H10 the registry itself may" "" "" App/Models/ShortcutRegistry.swift

# ---- H11 to H18: what comes with the code
without() { start && git -C "$repo" rm --quiet "$1" && git -C "$repo" commit --quiet --amend --no-edit && prepare; }
without AppTests/GoodTests.swift && edit 's/ and the tests .*//; s/ \[control.log:dropWorks\]//'
expect "H11 app code without a test" "H11" "without a test"
edit '/^H22/i\
H11: N/A, only a colour name changed
'
expect "H11 a reason instead" "" "H11 only a colour name changed"
edit 's/^H11: .*/H11: N\/A/'
expect "H11 N/A without a reason" "H11" "N/A without a reason"
start && echo spec > "$repo/docs/spec/02-functional.md" && git -C "$repo" commit --quiet -a --amend --no-edit && prepare
expect "H12 app code without a spec entry" "H12" "without a spec entry"
without docs/decisions/2026-12/2026-12-09-good.md
expect "H13 app code without an ADR" "H13" "without an ADR"
start && prepare && rm "$work/build/gate-results/"*
expect "H14 no gate record" "H14" "no gate record of this commit"
prepare && gate "$good" 1
expect "H14 a failed gate" "H14" "exit: 1"
prepare && rm "$work/build/gate-results/"* && gate "$base"
expect "H14 the gate of another commit" "H14"
edit 's/^H22/H14: N\/A, the gate is slow today\nH22/'
expect "H14 cannot be N/A" "H14" "this id cannot be N/A"
start && prepare && echo x > "$repo/left-over.txt"
expect "H15 a file that is not committed" "H15" "left-over.txt"
rm "$repo/left-over.txt" && git -C "$repo" checkout --quiet main
expect "H15 no checkout to look at" "H15" "no worktree has this commit"
echo more | put docs/more.md && commit "docs(app): more"
git -C "$repo" checkout --quiet task
expect "H16 the base moved on" "H16" "does not contain its base"
git -C "$repo" branch --quiet -f main "$base"
start && echo x | put docs/x.md && git -C "$repo" add . && git -C "$repo" commit --quiet -m "fix(app): no trailers" && prepare
expect "H17 a commit without trailers" "H17" "no Co-Authored-By trailer, no Claude-Session trailer"
start && echo x | put docs/x.md && commit "more work" && prepare
expect "H17 not a Conventional Commit" "H17" "not a Conventional Commit"
echo x | code "H18 a file outside the stated paths" "H18" "Demo/x.txt is outside" Demo/x.txt
start && prepare && edit '/^Paths/d' BRIEF.md
expect "H18 no stated paths" "H18" "neither the brief nor the hand-back"
edit '$a\
Paths: .
' BRIEF.md
expect "H18 the whole repository" "H18" "names the whole repository"

# ---- H19 to H22: runs read by the script
prepare && run 1000004 "$good" 40 tree/h2-more=FAIL && edit '/^Control/i\
Run: more 1000004
'
expect "H19 a FAIL row" "H19" "tree/h2-more: FAIL in more"
edit '$a\
Accepted: H19 tree/h2-more: the hosted runner is too slow for it
' BRIEF.md
expect "H19 an exception the brief accepts" "" "H19 tree/h2-more: FAIL in more (1000004): the hosted runner"
edit '/^Accepted/d' BRIEF.md
edit '$a\
Accepted: H19 tree/h2-more: the hosted runner is too slow for it
'
expect "H19 the hand-back cannot accept it itself" "H19"
prepare && run 1000004 "$good" 40 tree/h2-more=missing && edit '/^Control/i\
Run: more 1000004
'
expect "H19 a requested row without a result" "H19" "tree/h2-more: NOT RUN"
prepare && run 1000004 "$good" 05 tree/h1-drop=FAIL && edit '/^Control/i\
Run: first 1000004
'
expect "H19 FAIL, then PASS with nothing changed" "H19" "with the same app and the same steps"
prepare && edit 's/1000002/1999999/'
expect "H19 a run that does not exist" "H19 H21 H27" "run 1999999 not found"
prepare && sed -i '' 's/completed/in_progress/' "$STUB_RUNS/1000002/view.json"
expect "H19 a run that is not finished" "H19 H21 H27" "not finished"
prepare && rm "$STUB_RUNS/1000001/evidence/requested.txt"
expect "H19 rows of an older run without requested.txt" ""
rm -r "$work/build/hosted" "$STUB_RUNS/1000001/evidence/a3-tree-h1-drop/results.txt"
expect "H19 its step list says what did not run" "H19 H22 H25 H26" "tree/h1-drop: NOT RUN"
start && echo 'struct Later {}' | put App/Views/Later.swift && commit && prepare
run_at() { sed -i '' "s/\"headSha\": \"[0-9a-f]*\"/\"headSha\": \"$2\"/" "$STUB_RUNS/$1/view.json"; }
run_at 1000002 "$good"
expect "H20 the last run has other app code" "H20 H21 H27" "ran other app code"
start && prepare && rm -r "$STUB_RUNS/1000002" && run 1000002 "$good" 20 DT.one=PASS C=PASS
expect "H21 a row of the standard list was not run" "H21" "D: not run on this app code"
prepare && edit '/^H22/d'
expect "H22 no control" "H22" "no answer"
prepare && run_at 1000003 "$good"
expect "H22 the control had the fix" "H22" "it is no control"
prepare && sed -i '' 's/FAIL/PASS/' "$STUB_RUNS/1000003/evidence/a3-tree-h1-drop/results.txt"
expect "H22 the control passed" "H22" "a control must FAIL"
prepare && echo "Test dropWorks() passed" > "$task/control.log"
expect "H22 a log in which nothing failed" "H22" "no line in which dropWorks failed"

# ---- H23 tokens
prepare && edit 's/hard cap 3M/hard cap 1.5M/' BRIEF.md
expect "H23 over the cap" "H23" "2.00M of 1.5M"
prepare && edit 's/agent-test/agent-none/'
expect "H23 a transcript that does not exist" "H23" "no usage found"

# ---- H24 to H31: answers
prepare && edit 's/^H24: "[^"]*"/H24: "words the PO never said"/'
expect "H24 a quote that is not in the brief" "H24" "no quote that is in BRIEF.md"
prepare && edit 's/ now: .*//'
expect "H24 not what happens now" "H24" "no \`now:\`"
prepare && edit 's/ Chat,//'
expect "H25 a surface is missing" "H25" "Chat: not mentioned"
prepare && edit 's/tree: done \[fix:tree.h1-drop\]/tree: done/'
expect "H25 done, but nothing shows it" "H25" "nothing shows it"
prepare && edit 's/ruled out, a drop needs a window/not run/'
expect "H26 a state that was not run" "H26" "minimised: not run"
prepare && edit 's/std:C/std:Z/'
expect "H27 a row that does not exist" "H27" "has no row or file Z"
prepare && edit 's/shot.png/other.png/'
expect "H28 a screenshot that does not exist" "H28" "names no screenshot that exists"
prepare && edit 's/ defects: none//'
expect "H28 visible defects not listed" "H28" "no \`defects:\`"
prepare && edit 's/^H29: .*/H29: <what was not run>/'
expect "H29 a placeholder of the template" "H29" "no answer"
prepare && edit 's/^H30: .*/H30: a window opened on the main screen once/'
expect "H30 the PO's Mac was touched" "H30" "not kept"
prepare && edit '/^H31/d'
expect "H31 no answer" "H31" "no answer"
prepare && edit '$a\
H31: a second answer to it
'
expect "an id answered twice" "H31" "answered twice"

# ---- the UI ids
prepare && edit '/^Run/d; /^H2[5-8]/,/^H29/{/^H29/!d;}; s/ \[control[^ ]*\]//' && edit 's/^H22: .*/H22: [control.log:dropWorks]/' && edit '$a\
UI: N/A, nothing on the screen changed
'
expect "UI: N/A is refused when UI code changed" "H19 H20 H21 H25 H26 H27 H28" "the branch changes UI code"
git -C "$repo" checkout --quiet -B task "$base" && echo 'print("a tool")' | put scripts/tool.swift && commit "build(tools): a tool"
handback=$(sed '/^Tip/d' "$task/HANDBACK.md")
prepare && { head -n 1 "$task/HANDBACK.md"; sed 's/^H22: .*/H22: N\/A, a tool with no check of its own/' <<< "$handback"; } > "$work/new"
mv "$work/new" "$task/HANDBACK.md"
expect "one UI line answers the UI ids of a task without UI" "" "H28 nothing on the screen changed"

# ---- usage, and one set of ids everywhere
judge --base no-such-ref
[ "$status" -eq 2 ] && pass "a base that does not exist is bad usage" || fail "a base that does not exist is bad usage" "$status"
ids() { grep -oE "$1" "$2" | grep -oE 'H[0-9][0-9]' | sort; }
process="$script_dir/../docs/process"
wanted=$(seq -f 'H%02g' 0 31)
[ "$(ids '^\| H[0-9][0-9] ' "$process/handover-checklist.md")" = "$wanted" ] && pass "the checklist has each id once" \
    || fail "the checklist has each id once"
[ "$(ids '^H[0-9][0-9]:' "$process/handback-template.md")" = "$(printf 'H22\n'; seq -f 'H%02g' 24 31)" ] \
    && pass "the template asks for each answer once" || fail "the template asks for each answer once"

if command -v shellcheck > /dev/null 2>&1; then
    if shellcheck -e SC2015,SC2016 "$script_dir/handover-check.sh" "$script_dir/test-handover-check.sh"; then
        pass "shellcheck"
    else
        fail "shellcheck"
    fi
fi

if [ "$failures" -eq 0 ]; then echo "test-handover-check: all cases passed"; else echo "test-handover-check: $failures failed"; fi
[ "$failures" -eq 0 ]
