#!/bin/bash
# hosted-step-list.sh <list file> <base dir> <out dir>: the A3.script step files of a hosted live-pointer list, for
# hosted-pointer.sh (ADR 2026-12-10-gate-job-green-when-it-ran). The list holds one step file per line, relative to
# <base dir> (`#` comments, blank lines and the line "standard", which hosted-pointer.sh reads itself, skipped).
# Prints the absolute path of every step file that exists, one per line.
# A step file that does not exist is a fault of the list, not of the runner: it gets a requested row
# (<out dir>/requested.txt: part, A3.script, name) and a NOT RUN result with the reason (<out dir>/<part>/results.txt), so
# pointer-verdict.py, failures.txt and scripts/handover-check.sh list it. A list file that does not exist is one such
# row, named after the list. Exit: 0 (also when steps are missing), 64 wrong arguments.
set -uo pipefail

[ "$#" -eq 3 ] || { echo "usage: hosted-step-list.sh <list file> <base dir> <out dir>" >&2; exit 64; }
list=$1 base=$2 out=$3
mkdir -p "$out" || exit 64

# not_run <name> <reason>: the requested row and its NOT RUN result.
not_run() {
    local part="a3-${1//\//-}"
    printf '%s\tA3.script\t%s\n' "$part" "$1" >> "$out/requested.txt"
    mkdir -p "$out/$part"
    printf 'mode: classic\nNOT RUN | A3.script | scripted walk | %s (a fault of the step list, not of the runner) | -\n' \
        "$2" > "$out/$part/results.txt"
    echo "hosted-step-list: NOT RUN $1: $2" >&2
}

if [ ! -f "$list" ]; then
    name=$(basename "$list")
    not_run "${name%.*}" "no list file ${list#"$base"/}"
    exit 0
fi
while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in "" | \#* | standard) continue ;; esac
    if [ -f "$base/$line" ]; then
        echo "$base/$line"
    else
        name=${line#steps/}
        not_run "${name%.steps}" "no step file $line"
    fi
done < "$list"
exit 0
