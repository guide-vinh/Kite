#!/bin/bash
# Prints the DerivedData folder of this checkout (ADR 2026-11-30 test-host-outside-documents): outside the checkout,
# under ~/Library/Developer/Kite-DerivedData/<checkout folder name>-<first 8 hex of the SHA-1 of its physical path>
# (characters other than A-Z a-z 0-9 . _ - in the folder name become -, so Make can use the path unquoted).
# The checkout may live in a privacy-protected folder (~/Documents, ~/Desktop); the ad hoc test host launched from a
# DerivedData folder there needs a Documents privacy prompt nobody can answer (LC2 TESTHANG). One folder per checkout,
# so worktrees never share build state, and the same name from the Makefile, the gate, the render scripts and the
# cleanup tools.
# Usage: scripts/derived-data-path.sh [<checkout root>]   (default: the checkout this script is in)
set -euo pipefail
root=$(cd "${1:-$(dirname "${BASH_SOURCE[0]}")/..}" && pwd -P)
hash=$(printf '%s' "$root" | shasum -a 1 | cut -c1-8)
name=$(basename "$root" | LC_ALL=C tr -c 'A-Za-z0-9._\n-' '-')
printf '%s/Library/Developer/Kite-DerivedData/%s-%s\n' "${HOME:?HOME is not set}" "$name" "$hash"
