#!/bin/bash
# Prints the value a Release build of one target sees for a build setting in project.yml (XcodeGen layout):
# targets.<target>.settings.configs.Release.<key> if that entry exists (even when empty), else
# targets.<target>.settings.base.<key>, else nothing. Quotes and trailing ` # comments` are removed. Used by
# scripts/dist.sh: project.yml keeps Debug-safe empty values in base (KITE_SPARKLE_PUBLIC_KEY: "") and the real ones
# under configs: Release:, so the first line of a key is not what the Release build uses.
# Usage: scripts/project-setting.sh <project.yml> <target> <key>
# Exit status: 0 (also when the key is absent), 1 if the file cannot be read, 2 on bad arguments.
set -u

[ $# -eq 3 ] || { echo "usage: $0 <project.yml> <target> <key>" >&2; exit 2; }
[ -r "$1" ] || { echo "project-setting: cannot read $1" >&2; exit 1; }

# Tracks the path of keys by indentation; list items and comments are skipped.
awk -v target="$2" -v want="$3" '
function clean(value) {
    sub(/^[ \t]+/, "", value)
    sub(/[ \t]+#.*$/, "", value)
    sub(/[ \t]+$/, "", value)
    if (value ~ /^".*"$/ || value ~ /^\047.*\047$/) value = substr(value, 2, length(value) - 2)
    return value
}
/^[ \t]*(#.*)?$/ { next }
/^[ \t]*- / { next }
{
    match($0, /^ */)
    indent = RLENGTH
    line = substr($0, indent + 1)
    colon = index(line, ":")
    if (colon == 0) next
    key = substr(line, 1, colon - 1)
    while (depth > 0 && indent <= indents[depth]) depth--
    depth++
    indents[depth] = indent
    keys[depth] = key
    path = ""
    for (i = 1; i <= depth; i++) path = path "/" keys[i]
    prefix = "/targets/" target "/settings/"
    if (path == prefix "configs/Release/" want && !has_release) { release = clean(substr(line, colon + 1)); has_release = 1 }
    if (path == prefix "base/" want && !has_base) { base = clean(substr(line, colon + 1)); has_base = 1 }
}
END {
    if (has_release) print release
    else if (has_base) print base
}' "$1"
