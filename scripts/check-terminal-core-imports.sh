#!/bin/bash
# Import lint for TerminalCore (ADR 0031 D1/D9, spec TE-PAR-09, TE-SEC-07): the emulator core must stay pure.
# Fails when a .swift file under the checked directory
#   - imports any module except Foundation (any form: plain, attributed such as `@preconcurrency import`,
#     `@testable import`, `@_exported import`, or a scoped `import struct X.Y`), or
#   - contains one of the words URLSession, Network, CFSocket, NSWorkspace, NSPasteboard, Logger, FileManager,
#     FileHandle, Process, or
#   - reads a file or URL through Foundation: a type's initializer with `contentsOf:` / `contentsOfFile:`
#     (`Data(contentsOf:)`, `String(contentsOf:)`, `.init(contentsOf:)` …). `append(contentsOf:)` and
#     `insert(contentsOf:at:)` of the standard library start lowercase and are allowed (brief T18 fix round 1, SEC-10).
# Usage: scripts/check-terminal-core-imports.sh [directory]
#   directory defaults to Packages/TerminalKit/Sources/TerminalCore under the repo root.
# Prints every offending file:line. Exit status: 0 clean, 1 on any hit, 2 when the directory does not exist.

set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
default_dir="$script_dir/../Packages/TerminalKit/Sources/TerminalCore"
target_dir=${1:-$default_dir}

if [ ! -d "$target_dir" ]; then
    echo "check-terminal-core-imports: directory not found: $target_dir" >&2
    exit 2
fi

# Optional attributes before `import`, e.g. `@preconcurrency ` or `@_spi(Name) `.
attributes='(@[A-Za-z_]+(\([^)]*\))?[[:space:]]+)*'
# Any import declaration, also one following `;` on the same line.
import_pattern="(^|;)[[:space:]]*${attributes}import[[:space:]]"
# The only allowed import line: Foundation alone on its line (an end-of-line comment is fine).
allowed_pattern="^[0-9]+:[[:space:]]*${attributes}import[[:space:]]+Foundation[[:space:]]*(//.*)?$"
forbidden_words='URLSession|Network|CFSocket|NSWorkspace|NSPasteboard|Logger|FileManager|FileHandle|Process'
# A capitalised name (a type) or `.init` called with `contentsOf:` or `contentsOfFile:` as its first label.
contents_pattern='([A-Z][A-Za-z0-9_]*|\.init)[[:space:]]*\([[:space:]]*contentsOf(File)?[[:space:]]*:'

hits=""
while IFS= read -r -d '' file; do
    if [ ! -r "$file" ]; then # fail closed: a file we cannot read is a hit
        hits+="$file:0 (unreadable)"$'\n'
        continue
    fi
    bad_imports=$(grep -nE "$import_pattern" "$file" | grep -vE "$allowed_pattern")
    bad_words=$(grep -nwE "$forbidden_words" "$file")
    bad_reads=$(grep -nE "$contents_pattern" "$file")
    for line in $(printf '%s\n%s\n%s\n' "$bad_imports" "$bad_words" "$bad_reads" | cut -d: -f1 | sort -nu); do
        hits+="$file:$line"$'\n'
    done
done < <(find "$target_dir" -type f -name '*.swift' -print0)

if [ -n "$hits" ]; then
    printf '%s' "$hits"
    echo "check-terminal-core-imports: TerminalCore may import Foundation only and must not use I/O, UI or network APIs" >&2
    exit 1
fi
exit 0
