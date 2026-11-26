#!/bin/bash
# Decision-record layout check (`make test-decisions`, part of `make test`; ADR 2026-11-26, one file per decision):
#   - scripts/decisions.py check on this repository: every dated file's name matches its `Date:` line, every file sits
#     in its month folder, and docs/DECISIONS.md holds no `## YYYY-` entry;
#   - self-test of the check and of `index` on fake trees in a temporary folder: a good tree passes; a Date line that
#     disagrees with the name, a file in the wrong month folder, a dated file outside a month folder, a bad name and a
#     `## YYYY-` entry in DECISIONS.md each fail; the index lists dated and numbered records newest first.
# Exit status: 0 if every case passes, 1 otherwise.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd "$script_dir/.." && pwd)
tool=(python3 -I "$script_dir/decisions.py")

work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-decisions: mktemp failed" >&2; exit 1; }
trap 'rm -rf "${work:?}"' EXIT

failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }

# record <tree> <relative path> <title> <date>: writes one decision file.
record() {
    mkdir -p "$(dirname "$1/docs/decisions/$2")"
    printf '# %s\n- **Date:** %s\n- **Author:** Supervisor\n\n- **Decision:** x\n' "$3" "$4" >"$1/docs/decisions/$2"
}

# good_tree <tree>: a valid layout with two dated records, one numbered ADR, the templates and the pointer page.
good_tree() {
    mkdir -p "$1/docs/decisions"
    printf '# Decisions\n\nPointer page.\n\n## Find a decision\n' >"$1/docs/DECISIONS.md"
    printf '# Decision records\n' >"$1/docs/decisions/README.md"
    printf '# NNNN — <Title>\n- **Date:** YYYY-MM-DD\n' >"$1/docs/decisions/0000-template.md"
    printf '# <Title>\n- **Date:** YYYY-MM-DD\n' >"$1/docs/decisions/template.md"
    record "$1" 0001-first-adr.md "0001 — First ADR" 2026-10-28
    record "$1" 2026-11/2026-11-02-older-call.md "Older call" 2026-11-02
    record "$1" 2026-12/2026-12-01-newer-call.md "Newer call" 2026-12-01
}

# check_fails <name> <tree> <expected message part>
check_fails() {
    local out
    if out=$("${tool[@]}" check "$2" 2>&1); then
        fail "$1" "check passed"
    elif [[ "$out" != *"$3"* ]]; then
        fail "$1" "message: $out"
    else
        pass "$1"
    fi
}

if out=$("${tool[@]}" check "$repo" 2>&1); then pass "repository layout"; else fail "repository layout" "$out"; fi

good_tree "$work/good"
if out=$("${tool[@]}" check "$work/good" 2>&1); then pass "good tree"; else fail "good tree" "$out"; fi

expected=$'2026-12-01  Newer call  docs/decisions/2026-12/2026-12-01-newer-call.md
2026-11-02  Older call  docs/decisions/2026-11/2026-11-02-older-call.md
2026-10-28  0001 — First ADR  docs/decisions/0001-first-adr.md'
if [[ "$("${tool[@]}" index "$work/good")" == "$expected" ]]; then pass "index newest first"; else fail "index newest first"; fi

good_tree "$work/date"
record "$work/date" 2026-11/2026-11-03-wrong-date.md "Wrong date" 2026-11-04
check_fails "Date line disagrees with name" "$work/date" "2026-11-03-wrong-date.md: Date line 2026-11-04"

good_tree "$work/month"
record "$work/month" 2026-11/2026-12-05-wrong-month.md "Wrong month" 2026-12-05
check_fails "wrong month folder" "$work/month" "belongs in docs/decisions/2026-12/"

good_tree "$work/top"
record "$work/top" 2026-11-06-at-top.md "At top" 2026-11-06
check_fails "dated file outside a month folder" "$work/top" "2026-11-06-at-top.md: a dated decision belongs in"

good_tree "$work/name"
record "$work/name" "2026-11/2026-11-07 Bad Name.md" "Bad name" 2026-11-07
check_fails "bad file name" "$work/name" "name is not YYYY-MM-DD-<kebab-slug>.md"

good_tree "$work/log"
printf '\n## 2026-11-08 — Appended again\n- x\n' >>"$work/log/docs/DECISIONS.md"
check_fails "entry appended to DECISIONS.md" "$work/log" "docs/DECISIONS.md: has a '## YYYY-' entry"

if ((failures > 0)); then
    echo "test-decisions: $failures case(s) failed" >&2
    exit 1
fi
echo "test-decisions: all cases passed"
