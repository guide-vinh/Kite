#!/bin/bash
# Error-language guard (RV-REL3): a view model, model or view must keep a typed error and let the view word it with
# its `\.locale` (`LocaleMessageError.message(locale:)`, `ErrorMessage.text(_:locale:)`). Turning the error into a
# String with `.localizedDescription` or `.errorDescription` fixes the process's language, so a Vietnamese view in an
# English process shows English.
# Fails on any line under the checked directories that reads `.localizedDescription` or `.errorDescription`, except
#   - a declaration (`var errorDescription`),
#   - a log line (it holds `logger.`, `Logger` or `privacy:`),
#   - a comment line (`//`, `///`),
#   - a line right under a `// process-language: <reason>` comment (tests-only accessors, system text, logs).
# Usage: scripts/check-error-locale.sh [directory...]
#   directories default to App and Packages/TerminalKit/Sources/TerminalUI under the repo root.
# Prints every offending file:line. Exit status: 0 clean, 1 on any hit, 2 when a directory does not exist.

set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root="$script_dir/.."
if [ "$#" -gt 0 ]; then
    targets=("$@")
else
    targets=("$root/App" "$root/Packages/TerminalKit/Sources/TerminalUI")
fi

for target in "${targets[@]}"; do
    if [ ! -d "$target" ]; then
        echo "check-error-locale: directory not found: $target" >&2
        exit 2
    fi
done

hits=""
while IFS= read -r -d '' file; do
    found=$(awk '
        /\.(localizedDescription|errorDescription)([^A-Za-z0-9_]|$)/ {
            line = $0
            exempt = (line ~ /var errorDescription/) || (line ~ /logger\.|Logger|privacy:/) \
                || (line ~ /^[[:space:]]*\/\//) || (previous ~ /\/\/ process-language: /)
            if (!exempt) { print FILENAME ":" FNR }
        }
        { previous = $0 }
    ' "$file")
    if [ -n "$found" ]; then
        hits+="$found"$'\n'
    fi
done < <(find "${targets[@]}" -type f -name '*.swift' -print0)

if [ -n "$hits" ]; then
    printf '%s' "$hits"
    echo "check-error-locale: keep the typed error and word it with the view's locale (message(locale:));" \
        "mark a deliberate process-language read with a '// process-language: <reason>' line above it" >&2
    exit 1
fi
exit 0
