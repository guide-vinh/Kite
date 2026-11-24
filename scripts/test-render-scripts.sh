#!/bin/bash
# Self-test of the render tools (`make test-render-scripts`, part of `make test`; temporary folders only):
#   - scripts/render/suites-for-changes.py on a fake repository with a tiny App / AppTests tree: a changed view selects
#     its suite, a changed support type the suites that use it, a static constant only its users; a strings catalog
#     selects every suite, docs select none, comments alone select none; uncommitted, untracked and deleted files;
#     a file without a type selects every suite; unit tests are ignored; --head; the full-matrix hint;
#   - scripts/render/run-renders.sh with a stub xcodebuild: batches, summary, restarts, failures, the lock, the
#     KITE_RENDER_FULL pass-through;
#   - swift test of scripts/render-diff (pixel compare, families, clustering, report).
# No global git configuration is read. Exit status: 0 if every case passes, 1 otherwise.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
suites_tool=(python3 -I "$script_dir/render/suites-for-changes.py")
run_renders="$script_dir/render/run-renders.sh"

work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-render-scripts: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }
# selected <name> <expected suites, space separated, sorted> <tool arguments...>: runs the tool in the fake repo.
selected() {
    local name=$1 expected=$2 actual
    shift 2
    (cd "$work/repo" && "${suites_tool[@]}" "$@") > "$work/out" 2>&1 || { fail "$name" "tool exit $?"; return; }
    actual=$(grep -v '^#' "$work/out" | grep -v -e '^scripts/' -e '^KITE_RENDER_FULL' | sort | tr '\n' ' ' | sed 's/ $//')
    if [ "$actual" = "$expected" ]; then pass "$name"; else fail "$name" "got '$actual', expected '$expected'"; fi
}
out_has() { if grep -qF -- "$2" "$work/out"; then pass "$1"; else fail "$1" "no '$2' in output"; fi; }
git_in() { git -C "$work/repo" -c user.name=Tester -c user.email=tester@example.com "$@" > /dev/null; }
put() { mkdir -p "$(dirname "$work/repo/$1")" && cat > "$work/repo/$1"; }
commit_all() { git_in add . && git_in commit -q -m "$1"; }
reset_to_base() { git_in checkout -q -f main && git_in clean -q -fd && git_in branch -q -D topic 2> /dev/null; git_in checkout -q -b topic; }

make_repo() {
    git init -q -b main "$work/repo"
    put App/Constants/Layout.swift <<'EOF'
enum Layout {
    static let alphaWidth = 10
    static let betaWidth = 20
}
EOF
    put App/Views/AlphaView.swift <<'EOF'
import SwiftUI

/// The alpha screen.
struct AlphaView: View {
    var body: some View {
        Text("alpha \(1 + 1)").frame(width: Layout.alphaWidth)
    }
}
EOF
    put App/Views/BetaView.swift <<'EOF'
import SwiftUI

struct BetaView: View {
    let title: String
    var body: some View { Text(title).frame(width: Layout.betaWidth) }
}
EOF
    put App/Theme/Tint.swift <<'EOF'
enum Tint { static let accent = 1 }
EOF
    put App/Resources/Localizable.xcstrings <<< '{}'
    put docs/notes.md <<< 'notes'
    put AppTests/Support/BetaWindow.swift <<'EOF'
enum BetaWindow {
    static func make() -> BetaView { BetaView(title: "beta") }
}
EOF
    put AppTests/Snapshots/AlphaSnapshotTests.swift <<'EOF'
import Testing
struct AlphaSnapshotTests {
    @Test func render() { _ = AlphaView() }
}
EOF
    put AppTests/Snapshots/BetaSnapshotTests.swift <<'EOF'
import Testing
struct BetaSnapshotTests {
    @Test func render() { _ = BetaWindow.make() }
}
EOF
    put AppTests/Snapshots/GammaSnapshotTests.swift <<'EOF'
import Testing
struct GammaSnapshotTests {
    @Test func render() { _ = "gamma" }
}
EOF
    put AppTests/AlphaLogicTests.swift <<'EOF'
import Testing
struct AlphaLogicTests {
    @Test func logic() { _ = AlphaView() }
}
EOF
    commit_all base
    git_in checkout -q -b topic
}

suites_cases() {
    make_repo
    sed -i '' 's/alpha \\(1 + 1)/alpha \\(2 + 2)/' "$work/repo/App/Views/AlphaView.swift" && commit_all view
    selected "changed view selects its suite" "AlphaSnapshotTests"
    out_has "reason names the changed file" "# AlphaSnapshotTests: references AlphaView (changed: App/Views/AlphaView.swift)"
    out_has "render command" "scripts/render/run-renders.sh <out-dir> AlphaSnapshotTests"

    reset_to_base
    sed -i '' 's/"beta"/"beta two"/' "$work/repo/AppTests/Support/BetaWindow.swift" && commit_all support
    selected "changed support type selects the suites using it" "BetaSnapshotTests"

    reset_to_base
    sed -i '' 's/betaWidth = 20/betaWidth = 24/' "$work/repo/App/Constants/Layout.swift" && commit_all constant
    selected "changed static constant selects only its users" "BetaSnapshotTests"
    out_has "constant reason" "# BetaSnapshotTests: references BetaWindow.make → BetaView → Layout.betaWidth (changed: App/Constants/Layout.swift)"

    reset_to_base
    echo '{"x":1}' > "$work/repo/App/Resources/Localizable.xcstrings" && commit_all strings
    selected "strings catalog selects every suite" "AlphaSnapshotTests BetaSnapshotTests GammaSnapshotTests"
    out_has "says why every suite" "every suite: not Swift: App/Resources/Localizable.xcstrings"

    reset_to_base
    echo 'more' >> "$work/repo/docs/notes.md" && commit_all docs
    selected "docs only select none" ""
    out_has "nothing to render" "# nothing to render"

    reset_to_base
    sed -i '' 's|/// The alpha screen.|/// The first screen.|' "$work/repo/App/Views/AlphaView.swift" && commit_all comment
    selected "comment-only change selects none" ""
    out_has "comment-only note" "# comments only: App/Views/AlphaView.swift"

    reset_to_base
    sed -i '' 's/alpha \\(1 + 1)/alpha!/' "$work/repo/App/Views/AlphaView.swift"
    put App/Views/NewView.swift <<< 'struct NewView {}'
    selected "uncommitted change and untracked file count" "AlphaSnapshotTests"

    reset_to_base
    git_in rm -q App/Views/BetaView.swift && commit_all delete
    selected "deleted type selects the suites that used it" "BetaSnapshotTests"

    reset_to_base
    put App/Views/Helpers.swift <<< 'func helper() -> Int { 1 }' && commit_all helper
    selected "Swift file without a type selects every suite" "AlphaSnapshotTests BetaSnapshotTests GammaSnapshotTests"

    reset_to_base
    sed -i '' 's/logic()/logicTwo()/' "$work/repo/AppTests/AlphaLogicTests.swift" && commit_all unit
    selected "unit test change selects none" ""

    reset_to_base
    sed -i '' 's/"gamma"/"gamma two"/' "$work/repo/AppTests/Snapshots/GammaSnapshotTests.swift" && commit_all suite
    git_in checkout -q main
    selected "--head reads the revision" "GammaSnapshotTests" --base main --head topic
    out_has "own file reason" "# GammaSnapshotTests: its file changed (AppTests/Snapshots/GammaSnapshotTests.swift)"

    reset_to_base
    sed -i '' 's/accent = 1/accent = 2/' "$work/repo/App/Theme/Tint.swift"
    sed -i '' 's/alpha \\(1 + 1)/alpha \\(Tint.accent)/' "$work/repo/App/Views/AlphaView.swift" && commit_all tint
    selected "theme change with the hint" "AlphaSnapshotTests" --full-matrix-hint --out /tmp/renders
    out_has "full-matrix hint" "KITE_RENDER_FULL=1 scripts/render/run-renders.sh /tmp/renders AlphaSnapshotTests"
    selected "no hint without the flag" "AlphaSnapshotTests"
    if grep -q KITE_RENDER_FULL "$work/out"; then fail "hint only with the flag"; else pass "hint only with the flag"; fi
}

# Stub xcodebuild: one file per -only-testing suite in the snapshot folder; "Flaky" restarts, "Broken" fails.
make_stub() {
    cat > "$work/xcodebuild-stub" <<'EOF'
#!/bin/bash
status=0
for argument in "$@"; do
    case "$argument" in
    -only-testing:KiteTests/*)
        suite=${argument#-only-testing:KiteTests/}
        echo "full=${TEST_RUNNER_KITE_RENDER_FULL:-none}" > "$TEST_RUNNER_KITE_SNAPSHOT_DIR/$suite.png"
        [ "$suite" = Flaky ] && echo "Restarting after unexpected exit"
        [ "$suite" = Broken ] && status=65
        [ -n "${STUB_LOCK:-}" ] && { grep -q "pid=" "$STUB_LOCK/owner" || status=66; }
        ;;
    esac
done
exit "$status"
EOF
    chmod +x "$work/xcodebuild-stub"
}

renders_cases() {
    make_stub
    local out="$work/renders" status
    KITE_RENDER_BATCH=2 KITE_RENDER_XCODEBUILD="$work/xcodebuild-stub" "$run_renders" "$out" One Two Flaky Four Five \
        > "$work/out" 2>&1
    status=$?
    if [ "$status" -eq 0 ]; then pass "renders exit 0"; else fail "renders exit 0" "exit $status"; fi
    if [ "$(grep -c '^batch ' "$out.logs/summary.txt")" -eq 3 ]; then pass "five suites in three batches"; else
        fail "five suites in three batches"; fi
    if grep -q '^batch 2: exit=0 restarts=1 .*suites=Flaky Four$' "$out.logs/summary.txt"; then pass "restarts counted"
    else fail "restarts counted"; fi
    if grep -q '^done: batches=3 failed=0 files=5$' "$out.logs/summary.txt"; then pass "file count"; else
        fail "file count"; fi
    if [ -f "$out.logs/batch-3.log" ]; then pass "log per batch"; else fail "log per batch"; fi
    if grep -q 'full=none' "$out/One.png"; then pass "no full matrix by default"; else fail "no full matrix by default"; fi

    KITE_RENDER_FULL=1 KITE_HEAVY_LOCK="$work/lock" STUB_LOCK="$work/lock" KITE_RENDER_XCODEBUILD="$work/xcodebuild-stub" \
        "$run_renders" "$work/full" One Broken > "$work/out" 2>&1
    status=$?
    if [ "$status" -eq 1 ]; then pass "failed batch exits 1"; else fail "failed batch exits 1" "exit $status"; fi
    if grep -q '^batch 1: exit=65 ' "$work/full.logs/summary.txt"; then pass "failure in summary"; else
        fail "failure in summary"; fi
    if grep -q 'full=1' "$work/full/One.png"; then pass "KITE_RENDER_FULL passed through"; else
        fail "KITE_RENDER_FULL passed through"; fi
    if [ ! -e "$work/lock" ]; then pass "lock released"; else fail "lock released"; fi

    "$run_renders" "$work/x" > /dev/null 2>&1
    status=$?
    if [ "$status" -eq 2 ]; then pass "usage exits 2"; else fail "usage exits 2" "exit $status"; fi
}

suites_cases
renders_cases
if swift test --package-path "$script_dir/render-diff" > "$work/swift-test.log" 2>&1; then
    pass "swift test render-diff ($(grep -c '✔ Test' "$work/swift-test.log") tests)"
else
    tail -40 "$work/swift-test.log"
    fail "swift test render-diff"
fi
if grep -q 'warning:' "$work/swift-test.log"; then fail "render-diff builds without warnings"; else
    pass "render-diff builds without warnings"; fi

if [ "$failures" -ne 0 ]; then
    echo "test-render-scripts: $failures failure(s)"
    exit 1
fi
echo "test-render-scripts: all passed"
