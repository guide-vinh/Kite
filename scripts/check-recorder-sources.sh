#!/bin/bash
# Recorder source gate (brief T16 A5), run by `make lint`. Fails when
#   - `TerminalRecorder` or `KITE_TERMREC_DIR` appears in a .swift file under App/ or Packages/*/Sources outside a
#     `#if KITE_TERMINAL_RECORDER` region (line-based #if/#elseif/#else/#endif depth tracker; nested #if inside the
#     region stay in it; the #else/#elseif branch of the recorder #if is outside it), or
#   - a file in Packages/TerminalKit/Sources/TerminalKit/Recorder/ is not wrapped whole: its first line after comments
#     and blank lines must be `#if KITE_TERMINAL_RECORDER`, and nothing but comments may follow its matching #endif.
# Usage: scripts/check-recorder-sources.sh [repo root]   (defaults to this script's repository)
# Prints file:line of every hit. Exit status: 0 clean, 1 on any hit, 2 when a directory is missing.

set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=${1:-"$script_dir/.."}
recorder_dir="$root/Packages/TerminalKit/Sources/TerminalKit/Recorder"

if [ ! -d "$root/App" ] || [ ! -d "$root/Packages" ]; then
    echo "check-recorder-sources: App/ or Packages/ not found under $root" >&2
    exit 2
fi

# Prints "file:line" for every pattern hit outside a recorder region; with wrapped=1 also for a file that is not
# wrapped whole in one recorder region.
scan='
function trim(text) { sub(/^[ \t]+/, "", text); sub(/[ \t]+$/, "", text); return text }
BEGIN { depth = 0; inside = 0; started = 0; closed = 0 }
{
    line = trim($0)
    is_code = line != "" && line !~ /^\/\//
    if (wrapped && is_code && !started) {
        started = 1
        if (line != "#if KITE_TERMINAL_RECORDER") { print FILENAME ":" FNR " (file not wrapped in #if KITE_TERMINAL_RECORDER)" }
    } else if (wrapped && is_code && closed) {
        print FILENAME ":" FNR " (code after the recorder region)"
    }
    if (line ~ /^#if[ \t]/) {
        depth++
        recorder[depth] = (line ~ /^#if[ \t]+KITE_TERMINAL_RECORDER([ \t]|\/\/|$)/)
    } else if (line ~ /^#(elseif|else)([ \t]|$)/) {
        recorder[depth] = 0
    } else if (line ~ /^#endif/) {
        depth--
        if (depth == 0 && started) { closed = 1 }
    } else if ($0 ~ /TerminalRecorder|KITE_TERMREC_DIR/) {
        inside = 0
        for (level = 1; level <= depth; level++) { if (recorder[level]) { inside = 1 } }
        if (!inside) { print FILENAME ":" FNR " (recorder name outside #if KITE_TERMINAL_RECORDER)" }
    }
}
'

hits=""
while IFS= read -r -d '' file; do
    wrapped=0
    case "$file" in
        "$recorder_dir"/*) wrapped=1 ;;
    esac
    hits+=$(awk -v wrapped="$wrapped" "$scan" "$file")$'\n'
done < <(find "$root/App" "$root"/Packages/*/Sources -type f -name '*.swift' -print0)

hits=$(printf '%s' "$hits" | sed '/^$/d')
if [ -n "$hits" ]; then
    printf '%s\n' "$hits"
    echo "check-recorder-sources: recorder code must stay inside #if KITE_TERMINAL_RECORDER (brief T16 A5)" >&2
    exit 1
fi
exit 0
