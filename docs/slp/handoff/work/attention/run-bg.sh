#!/bin/bash
# ATTENTION: runs attention step files one after another in background mode (each through audit3/run.sh, which takes
# and releases build/heavy.lock itself). Usage: run-bg.sh <tag> <steps file name>...   (APPEAR=dark for dark)
WT=/Users/vinh/Documents/GitHub/Kite-attention
LOGS=$WT/docs/slp/handoff/work/attention/logs
tag=$1; shift
first=1
for f in "$@"; do
    name=$(basename "$f" .steps)
    if [ "$first" = 1 ]; then sb=0; first=0; else sb=1; fi
    SKIP_BUILD=${SKIP_BUILD:-$sb} MODE=background KITE_TREE=$WT "$WT/scripts/live-check/audit3/run.sh" \
        "$WT/scripts/live-check/audit3/steps/attention/$name.steps" "${APPEAR:-light}" > "$LOGS/$tag-$name.log" 2>&1
    echo "$name exit $?" >> "$LOGS/$tag-done.txt"
done
echo ALLDONE >> "$LOGS/$tag-done.txt"
