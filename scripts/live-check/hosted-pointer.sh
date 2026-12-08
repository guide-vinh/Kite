#!/bin/bash
# Replaces scripts/live-check/hosted-pointer.sh on a gate branch: rounds of drags from a plain SwiftUI app, no Kite code.
set -uo pipefail
[ "${RUNNER_ENVIRONMENT:-}" = github-hosted ] || { echo "hosted runner only" >&2; exit 3; }
HERE=$(cd "$(dirname "$0")" && pwd); OUT=${HOSTED_EVIDENCE_DIR:?}; mkdir -p "$OUT"; W=$(mktemp -d); sw_vers | tee "$OUT/os.txt"
for role in source receiver; do
  A=$W/Probe$role.app/Contents; mkdir -p "$A/MacOS"
  [ -x "$W/probe" ] || swiftc -swift-version 5 -Onone -target arm64-apple-macos14.0 -o "$W/probe" "$HERE/probe/main.swift" || exit 3
  cp "$W/probe" "$A/MacOS/Probe$role"
  plutil -create xml1 "$A/Info.plist"; plutil -insert CFBundleExecutable -string "Probe$role" "$A/Info.plist"
  plutil -insert CFBundleIdentifier -string "com.example.probe.$role" "$A/Info.plist"; plutil -insert CFBundlePackageType -string APPL "$A/Info.plist"
  codesign -s - -f "$W/Probe$role.app"
done
mkdir "$W/files"; for n in $(seq 10 29); do echo "t$n" > "$W/files/t$n.txt"; done
for round in 1 2 3 4 5 6; do
  "$W/Probereceiver.app/Contents/MacOS/Probereceiver" receiver > "$OUT/receiver$round.txt" 2>&1 & R=$!; sleep 3
  "$W/Probesource.app/Contents/MacOS/Probesource" source "$W/files" > "$OUT/source$round.txt" 2>&1 & S=$!; sleep 4
  [ $round = 1 ] && screencapture -x "$OUT/start.png"
  "$W/probe" driver $S 32 > "$OUT/driver$round.txt" 2>&1
  echo "round $round: $(cat "$OUT/driver$round.txt"); drops received $(grep -c '^drop' "$OUT/receiver$round.txt")" | tee -a "$OUT/summary.txt"
  kill $S $R 2>/dev/null; wait $S $R 2>/dev/null
done
sleep 25; cp "$HOME"/Library/Logs/DiagnosticReports/Probe* "$OUT/" 2>/dev/null; ls "$OUT"
! grep -q DIED "$OUT/summary.txt"
