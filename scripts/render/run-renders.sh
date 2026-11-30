#!/bin/bash
# Batched snapshot renders (brief RV1-P2, item 3): renders the given suites into <out-dir>, KITE_RENDER_BATCH suites
# (default 8) per xcodebuild run, with TEST_RUNNER_KITE_SNAPSHOT_DIR=<out-dir> (and TEST_RUNNER_KITE_RENDER_FULL when
# KITE_RENDER_FULL is set). Logs per batch in <out-dir>.logs/batch-N.log; <out-dir>.logs/summary.txt has per batch the
# exit status, the restarts ("Restarting after" lines), the seconds and the suites, then the file count.
# KITE_HEAVY_LOCK=<dir>: take that lock (mkdir, owner file with our pid) before each batch, release it after (only when
# the owner file still names our pid). Do not set it when the caller already holds the same lock.
# KITE_RENDER_XCODEBUILD overrides the xcodebuild command (the self-test uses a stub).
# Usage: scripts/render/run-renders.sh <out-dir> <suite>...   Exit 0 if every batch passed, 1 if one failed, 2 on usage.
set -euo pipefail

readonly DEFAULT_BATCH=8
readonly LOCK_POLL_SECONDS=10
readonly RESTART_MARK='Restarting after'

usage() {
    echo "usage: $0 <out-dir> <suite>..." >&2
    exit 2
}

[ "$#" -ge 2 ] || usage
out_dir=$1
shift
batch_size=${KITE_RENDER_BATCH:-$DEFAULT_BATCH}
case "$batch_size" in '' | *[!0-9]* | 0) echo "run-renders: KITE_RENDER_BATCH must be a positive number" >&2; exit 2 ;; esac
lock=${KITE_HEAVY_LOCK:-}
read -r -a xcodebuild <<< "${KITE_RENDER_XCODEBUILD:-xcodebuild}"

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)
# The same DerivedData as `make test` (outside the checkout, ADR 2026-11-30 test-host-outside-documents).
derived_data=$("$repo_root/scripts/derived-data-path.sh")
mkdir -p "$out_dir"
out_dir=$(cd "$out_dir" && pwd -P)
log_dir="$out_dir.logs"
mkdir -p "$log_dir"
summary="$log_dir/summary.txt"
: > "$summary"

take_lock() {
    [ -n "$lock" ] || return 0
    until mkdir "$lock" 2> /dev/null; do
        /bin/sleep "$LOCK_POLL_SECONDS"
    done
    printf 'run-renders pid=%s out=%s since=%s\n' "$$" "$out_dir" "$(date '+%Y-%m-%d %H:%M:%S')" > "$lock/owner"
}

release_lock() {
    [ -n "$lock" ] || return 0
    if grep -q "pid=$$ " "$lock/owner" 2> /dev/null; then
        rm -f "$lock/owner"
        rmdir "$lock"
    fi
}
trap release_lock EXIT

environment=("TEST_RUNNER_KITE_SNAPSHOT_DIR=$out_dir")
if [ -n "${KITE_RENDER_FULL:-}" ]; then
    environment+=("TEST_RUNNER_KITE_RENDER_FULL=$KITE_RENDER_FULL")
fi

run_batch() { # <number> <suite>...
    local number=$1 log status start seconds restarts
    shift
    local only=()
    for suite in "$@"; do only+=("-only-testing:KiteTests/$suite"); done
    log="$log_dir/batch-$number.log"
    take_lock
    start=$(date +%s)
    status=0
    (cd "$repo_root" && env "${environment[@]}" "${xcodebuild[@]}" -project Kite.xcodeproj -scheme Kite \
        -configuration Debug -destination 'platform=macOS' -derivedDataPath "$derived_data" \
        -clonedSourcePackagesDirPath build/SourcePackages -disableAutomaticPackageResolution \
        -skipPackagePluginValidation test "${only[@]}") > "$log" 2>&1 || status=$?
    seconds=$(($(date +%s) - start))
    release_lock
    restarts=$(grep -c "$RESTART_MARK" "$log" || true)
    echo "batch $number: exit=$status restarts=$restarts seconds=$seconds suites=$*" >> "$summary"
    echo "run-renders: batch $number: exit=$status restarts=$restarts seconds=$seconds"
    return "$status"
}

failed=0
number=0
suites=("$@")
for ((first = 0; first < ${#suites[@]}; first += batch_size)); do
    number=$((number + 1))
    run_batch "$number" "${suites[@]:first:batch_size}" || failed=$((failed + 1))
done
files=$(find "$out_dir" -type f | wc -l | tr -d ' ')
echo "done: batches=$number failed=$failed files=$files" >> "$summary"
echo "run-renders: batches=$number failed=$failed files=$files (summary: $summary)"
[ "$failed" -eq 0 ] || exit 1
