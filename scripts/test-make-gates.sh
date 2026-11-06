#!/bin/bash
# Self-test of the build/test gate mechanism (`make test-gates`; slow, not part of `make test`).
# Runs the repo's real scripts/run-logged.sh and scripts/check-warnings.sh THROUGH make, with a
# throwaway Makefile that mirrors the real recipes, in a fresh temp directory that is always removed.
# It never touches the repo's Packages/, build/ or any other repo file.
# Exit status: 0 if every case passes, 1 otherwise.
# shellcheck disable=SC2016  # the single-quoted $(...) below is make syntax written into a Makefile

set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
run_logged="$script_dir/run-logged.sh"
check_warnings="$script_dir/check-warnings.sh"
allowlist="$script_dir/allowed-warnings.txt"
make_bin=${MAKE:-make}

work=$(mktemp -d) || { echo "test-make-gates: mktemp failed" >&2; exit 1; }
trap 'rm -rf "$work"' EXIT

failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }

# Throwaway Makefile: same pattern as the real `build`/`test` recipes.
{
    printf 'SHELL := /bin/bash\n'
    printf '.PHONY: gate\n'
    printf 'gate:\n'
    printf '\t"$(RUN_LOGGED)" "$(LOG)" -- $(CMD)\n'
    printf '\t"$(CHECK_WARNINGS)" "$(LOG)" "$(ALLOWLIST)"\n'
    printf '.PHONY: check\n'
    printf 'check:\n'
    printf '\t"$(CHECK_WARNINGS)" "$(LOG)" "$(ALLOWLIST)"\n'
} > "$work/Makefile"
# The pre-fix pattern, for the optional sanity case (separate file: .SHELLFLAGS is global).
{
    printf 'SHELL := /bin/bash\n'
    printf '.SHELLFLAGS := -o pipefail -c\n'
    printf 'oldbug:\n'
    printf '\t@mkdir -p "$(dir $(LOG))"\n'
    printf '\t$(CMD) 2>&1 | tee "$(LOG)"\n'
} > "$work/Makefile.old"

# run_gate <log name> <command string>: prints make's exit status.
run_gate() {
    "$make_bin" -s -f "$work/Makefile" -C "$work" gate \
        RUN_LOGGED="$run_logged" CHECK_WARNINGS="$check_warnings" ALLOWLIST="$allowlist" \
        LOG="$work/logs/$1" CMD="$2" > "$work/$1.out" 2>&1
    echo "$?"
}

# run_check <log path> <allowlist path>: runs only the warning-gate recipe; prints make's exit status.
run_check() {
    "$make_bin" -s -f "$work/Makefile" -C "$work" check \
        CHECK_WARNINGS="$check_warnings" ALLOWLIST="$2" LOG="$1" > "$work/check.out" 2>&1
    echo "$?"
}

expect_nonzero() { # <name> <status>
    if [ "$2" -ne 0 ]; then pass "$1"; else fail "$1" "make exited 0"; fi
}

expect_zero() { # <name> <status> <make output file>
    if [ "$2" -eq 0 ]; then pass "$1"; else fail "$1" "make exited $2"; cat "$3"; fi
}

# 1. failing command
status=$(run_gate fail.log "false")
expect_nonzero "failing-command" "$status"

# 2. failing Swift Testing test in a temp SwiftPM package
pkg="$work/GatePkg"
mkdir -p "$pkg/Tests/GateTests"
cat > "$pkg/Package.swift" <<'SWIFT'
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GatePkg",
    platforms: [.macOS(.v14)],
    targets: [.testTarget(name: "GateTests")]
)
SWIFT
cat > "$pkg/Tests/GateTests/GateTests.swift" <<'SWIFT'
import Testing

@Test func deliberatelyFails() {
    #expect(1 == 2)
}
SWIFT
status=$(run_gate swift.log "swift test --package-path \"$pkg\"")
if [ "$status" -eq 0 ]; then
    fail "failing-swift-test" "make exited 0"
elif ! grep -q 'deliberatelyFails.*Expectation failed: 1 == 2' "$work/logs/swift.log"; then
    fail "failing-swift-test" "log does not contain the test output"
else
    pass "failing-swift-test"
fi

# 3. unapproved warning
status=$(run_gate warn.log "echo 'foo.swift:1:1: warning: something'")
expect_nonzero "unapproved-warning" "$status"

# 4. passing command with only approved warnings (matches an entry of the real allowlist)
approved='appintentsmetadataprocessor[123:456] warning: Metadata extraction skipped, no AppIntents.framework dependency found'
status=$(run_gate approved.log "echo '$approved'")
expect_zero "approved-warnings-only" "$status" "$work/approved.log.out"

# 5. passing command, no warnings
status=$(run_gate clean.log "echo all good")
expect_zero "clean-pass" "$status" "$work/clean.log.out"

# 6. run-logged directly: exit status preserved, output in the log
"$run_logged" "$work/direct/run.log" -- sh -c 'echo direct-output; exit 3' > /dev/null 2>&1
status=$?
if [ "$status" -ne 3 ]; then
    fail "run-logged-status" "expected 3, got $status"
elif ! grep -qx 'direct-output' "$work/direct/run.log"; then
    fail "run-logged-status" "output not in log"
else
    pass "run-logged-status"
fi

# 7. warning gate fails closed: missing log
status=$(run_check "$work/logs/does-not-exist.log" "$allowlist")
expect_nonzero "gate-missing-log" "$status"

# 8. warning gate fails closed: missing allowlist (log exists and is clean)
printf 'all good\n' > "$work/logs/present.log"
status=$(run_check "$work/logs/present.log" "$work/does-not-exist.txt")
expect_nonzero "gate-missing-allowlist" "$status"

# 9. warning gate fails closed: unreadable log (meaningless as root, who can read mode-000 files)
if [ "$(id -u)" -eq 0 ]; then
    echo "INFO gate-unreadable-log: skipped (running as root)"
else
    printf 'all good\n' > "$work/logs/unreadable.log"
    chmod 000 "$work/logs/unreadable.log"
    status=$(run_check "$work/logs/unreadable.log" "$allowlist")
    chmod 600 "$work/logs/unreadable.log"
    expect_nonzero "gate-unreadable-log" "$status"
fi

# Optional sanity: the old `cmd | tee log` recipe with .SHELLFLAGS (informational only).
"$make_bin" -s -f "$work/Makefile.old" -C "$work" oldbug LOG="$work/logs/old.log" CMD="false" > /dev/null 2>&1
old_status=$?
if [ "$old_status" -eq 0 ]; then
    echo "INFO old-pipe-bug: reproduced under $("$make_bin" --version | head -n 1) (failing command, make exited 0)"
else
    echo "INFO old-pipe-bug: not reproduced under $("$make_bin" --version | head -n 1) (make exited $old_status)"
fi

# 10–15. TerminalCore import lint (scripts/check-terminal-core-imports.sh) on temp directories only.
import_lint="$script_dir/check-terminal-core-imports.sh"

# lint_case <name> <swift source>: writes the source into a fresh temp dir, prints the lint's exit status.
lint_case() {
    local dir="$work/lint-$1"
    mkdir -p "$dir"
    printf '%s\n' "$2" > "$dir/Sample.swift"
    "$import_lint" "$dir" > "$work/lint-$1.out" 2>&1
    echo "$?"
}

status=$(lint_case clean "$(printf 'import Foundation\n\npublic enum Sample {}')")
expect_zero "core-lint-clean" "$status" "$work/lint-clean.out"

status=$(lint_case appkit "$(printf 'import Foundation\nimport AppKit')")
expect_nonzero "core-lint-import-appkit" "$status"

status=$(lint_case darwin "$(printf '@preconcurrency import Darwin')")
expect_nonzero "core-lint-preconcurrency-darwin" "$status"

status=$(lint_case network "$(printf 'import Network')")
expect_nonzero "core-lint-import-network" "$status"

status=$(lint_case urlsession "$(printf 'import Foundation\nlet s = URLSession.shared')")
expect_nonzero "core-lint-urlsession" "$status"

# SEC-10 (brief T18 fix round 1): Foundation's own I/O.
status=$(lint_case filemanager "$(printf 'import Foundation\nlet m = FileManager.default')")
expect_nonzero "core-lint-filemanager" "$status"

status=$(lint_case filehandle "$(printf 'import Foundation\nlet h = FileHandle.standardInput')")
expect_nonzero "core-lint-filehandle" "$status"

status=$(lint_case process "$(printf 'import Foundation\nlet p = Process()')")
expect_nonzero "core-lint-process" "$status"

status=$(lint_case data-contents "$(printf 'import Foundation\nlet d = try Data(contentsOf: url)')")
expect_nonzero "core-lint-data-contents-of" "$status"

status=$(lint_case string-contents "$(printf 'import Foundation\nlet s = try String(contentsOfFile: path)')")
expect_nonzero "core-lint-string-contents-of-file" "$status"

status=$(lint_case init-contents "$(printf 'import Foundation\nlet d: Data = try .init(contentsOf: url)')")
expect_nonzero "core-lint-init-contents-of" "$status"

status=$(lint_case append-contents "$(printf 'import Foundation\nvar a = [1]\na.append(contentsOf: [2])\na.insert(contentsOf: [0], at: 0)\nlet i = ProcessingInfo.self')")
expect_zero "core-lint-append-contents-of-allowed" "$status" "$work/lint-append-contents.out"

"$import_lint" "$work/lint-does-not-exist" > /dev/null 2>&1
status=$?
if [ "$status" -eq 2 ]; then pass "core-lint-missing-directory"; else fail "core-lint-missing-directory" "expected 2, got $status"; fi

if [ "$failures" -ne 0 ]; then
    echo "test-make-gates: $failures case(s) failed"
    exit 1
fi
echo "test-make-gates: all cases passed"
