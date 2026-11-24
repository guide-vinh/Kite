#!/bin/bash
# TEMB second guard (part of `make test`): the repo's project.yml passes scripts/check-demo-dependencies.py, and
# sabotaged copies of it (an extra dependency, another product, an App source, no demo target) fail it.
# Works on copies in a fresh temp directory that is always removed; never edits a repo file.
# Exit status: 0 if every case passes, 1 otherwise.

set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
check="$script_dir/check-demo-dependencies.py"
project="$script_dir/../project.yml"

work=$(mktemp -d) || { echo "test-demo-dependencies: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT

failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }

# expect <name> <wanted status> <project file>
expect() {
    python3 "$check" "$3" > "$work/$1.out" 2>&1
    local status=$?
    if [ "$status" -eq "$2" ]; then pass "$1"; else fail "$1" "exit $status, wanted $2"; cat "$work/$1.out"; fi
}

# sabotage <name> <old> <new>: writes a copy whose first <old> at or after the demo target's line is <new> (Python
# string escapes such as \n allowed), prints its path. The copy is unchanged (and its case then fails) without <old>.
sabotage() {
    python3 - "$project" "$2" "$3" "$work/$1.yml" <<'PY'
import codecs, sys
text = open(sys.argv[1], encoding="utf-8").read()
old, new = (codecs.decode(arg, "unicode_escape") for arg in sys.argv[2:4])
start = text.index("  TerminalEmbedDemo:")
open(sys.argv[4], "w", encoding="utf-8").write(text[:start] + text[start:].replace(old, new, 1))
PY
    echo "$work/$1.yml"
}

demo_dependency='      - package: TerminalKit\n        product: TerminalUI\n'

expect "repo-project-passes" 0 "$project"
expect "extra-dependency-fails" 1 "$(sabotage extra "$demo_dependency" "$demo_dependency      - package: ProcessKit\n")"
expect "other-product-fails" 1 "$(sabotage product "$demo_dependency" '      - package: TerminalKit\n')"
expect "app-source-fails" 1 "$(sabotage source '      - path: Demo/TerminalEmbedDemo\n' \
    '      - path: Demo/TerminalEmbedDemo\n      - path: App\n')"
expect "missing-target-fails" 1 "$(sabotage missing '  TerminalEmbedDemo:\n' '  OtherDemo:\n')"

if [ "$failures" -ne 0 ]; then
    echo "test-demo-dependencies: $failures case(s) failed"
    exit 1
fi
echo "test-demo-dependencies: all cases passed"
