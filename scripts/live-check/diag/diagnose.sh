#!/bin/bash
# DRAGCRASH: the real live-check harness on today's app, first with the helper that lives on after its drag, then as it was.
set -uo pipefail
[ "${RUNNER_ENVIRONMENT:-}" = github-hosted ] || { echo "hosted runner only" >&2; exit 3; }
cd "$(git rev-parse --show-toplevel)"; OUT=${DIAG_OUT:?}; mkdir -p "$OUT"; L=scripts/live-check/audit3/hosted-steps.txt; D=scripts/live-check/diag
make generate && make build > /dev/null || exit 3
echo "| Harness | Step files passed | Crash reports | Received drops out | Drops onto Kite |
| --- | --- | --- | --- | --- |" > "$OUT/summary.md"
phase() { # <name> <list>
  cp "$D/$2" "$L"; rm -f "$HOME/Library/Logs/DiagnosticReports/"KiteAgentCheck*
  swift build -c release --package-path scripts/live-check > "$OUT/build-$1.txt" 2>&1 || return 3
  HOSTED_EVIDENCE_DIR="$OUT/$1" scripts/live-check/hosted-pointer.sh > "$OUT/$1.log" 2>&1
  sleep 25; cp "$HOME/Library/Logs/DiagnosticReports/"KiteAgentCheck* "$OUT/$1/" 2>/dev/null
  local logs; logs=$(find "$OUT/$1" -name run.log)
  # shellcheck disable=SC2086
  echo "| $1 | $(grep -c PASS "$OUT/$1/verdict.txt") of $(grep -c . "$D/$2") | $(ls "$HOME/Library/Logs/DiagnosticReports" | grep -c KiteAgentCheck) | $(cat $logs | grep -cE 'receiver: .*received [0-9]') | $(cat $logs | grep -cE 'drag source: .*dropped 1') |" | tee -a "$OUT/summary.md"
  { echo "== $1"; cut -c1-220 "$OUT/$1/verdict.txt"; } | tee -a "$OUT/crashes.txt"
}
phase fixed list-fixed.txt || exit 3
git apply -R "$D/linger.patch" || exit 3
phase unfixed list-unfixed.txt || exit 3
grep -qE '[1-9][0-9]* \| [0-9]+ \|$' "$OUT/summary.md"
