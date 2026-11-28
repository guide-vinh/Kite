#!/bin/bash
# Self-test of scripts/check-error-locale.sh: the real tree passes; sabotaged copies (a view model that stores an
# error's localizedDescription or errorDescription) fail; the allowed forms (declaration, log line, comment, a line
# under a process-language note) pass. Part of `make test`.

set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
check="$script_dir/check-error-locale.sh"
work=$(mktemp -d "${TMPDIR:-/tmp}/check-error-locale.XXXXXX")
trap 'rm -rf "$work"' EXIT
failures=0

expect() { # expect <status> <name> <swift source>
    local want=$1 name=$2 source=$3 dir="$work/$2"
    mkdir -p "$dir"
    printf '%s\n' "$source" > "$dir/Sample.swift"
    "$check" "$dir" > /dev/null 2>&1
    local got=$?
    if [ "$got" -ne "$want" ]; then
        echo "FAIL $name: exit $got, expected $want"
        failures=$((failures + 1))
    fi
}

expect 1 stored-localized 'final class M { var text: String?; func f(_ e: any Error) { text = e.localizedDescription } }'
expect 1 stored-description 'struct S { let e: GitError; var text: String? { e.errorDescription } }'
expect 1 view-text 'struct V { var body: some View { Text(verbatim: failure.error.localizedDescription) } }'
expect 0 declaration 'enum E: LocalizedError { case a; var errorDescription: String? { "a" } }'
expect 0 log-line 'func f() { logger.error("failed: \(error.localizedDescription, privacy: .public)") }'
expect 0 comment '/// Uses `errorDescription`, already localized.'
expect 0 noted $'// process-language: tests only\nvar message: String? { error?.errorDescription }'
expect 1 note-too-far $'// process-language: tests only\nlet a = 1\nvar message: String? { error?.errorDescription }'
expect 0 typed 'struct V { var body: some View { Text(verbatim: error.message(locale: locale)) } }'
"$check" "$work/does-not-exist" > /dev/null 2>&1
if [ "$?" -ne 2 ]; then
    echo "FAIL missing directory: expected exit 2"
    failures=$((failures + 1))
fi

if ! "$check"; then
    echo "FAIL the repository has error texts in the process's language (above)"
    failures=$((failures + 1))
fi

if [ "$failures" -gt 0 ]; then
    echo "test-check-error-locale: $failures failure(s)"
    exit 1
fi
echo "test-check-error-locale: ok"
