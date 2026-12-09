#!/bin/bash
# DRAGCRASH: rounds of tree row drags to another app, per variant of plan.txt, going on after a crash. Exit 0: measured.
set -uo pipefail
[ "${RUNNER_ENVIRONMENT:-}" = github-hosted ] || { echo "hosted runner only" >&2; exit 3; }
HERE=$(cd "$(dirname "$0")" && pwd); OUT=${DIAG_OUT:?}; W=$(cd "$(mktemp -d)" && pwd -P); mkdir -p "$OUT"
REPORTS=$HOME/Library/Logs/DiagnosticReports; ROUNDS=6; DRAGS=8; MINUTES=60
launchctl enable "gui/$(id -u)/com.apple.ReportCrash" 2>/dev/null; launchctl bootstrap "gui/$(id -u)" /System/Library/LaunchAgents/com.apple.ReportCrash.plist 2>/dev/null
echo "PROMPT='%1~ %# '" >> "$HOME/.zshrc"; export SHELL=/bin/zsh
sw_vers > "$OUT/os.txt"
swiftc -swift-version 5 -O -o "$W/bench" "$HERE/bench.swift" 2>/dev/null || { echo "bench does not build"; exit 3; }
mkdir "$W/do-tree"; for n in $(seq 10 59); do echo "t$n" > "$W/do-tree/t$n.txt"; done
source "$HERE/plan.sh"   # prepare() makes $W/apps/<name>/Kite.app; VARIANTS: "<label>|<app>|<modes>|<open flags>"
prepare || { echo "could not prepare the apps"; exit 3; }
for a in "$W"/apps/*/Kite.app; do echo "$a $(defaults read "$a/Contents/Info" CFBundleShortVersionString) $(codesign -dv "$a" 2>&1 | grep -E 'flags|Authority|Signature' | tr '\n' ' ')"; done | tee "$OUT/apps.txt"

pid_of() { pgrep -f "^$1/Contents/MacOS/Kite( |\$)" | head -1; }
stop() { local p; p=$(pid_of "$1"); [ -n "$p" ] && { kill "$p"; sleep 1; kill -9 "$p" 2>/dev/null; sleep 1; }; return 0; }
launch() { # <app> <open flags...>: a fresh Kite with the project open; prints its pid
  local app=$1 p="" i; shift
  defaults delete com.kite.app >/dev/null 2>&1; rm -rf "$HOME/Library/Application Support/Kite" "$HOME/Library/Application Support/com.kite.app" "$HOME/Library/Saved Application State/com.kite.app.savedState"
  defaults write com.kite.app updates.checksAutomatically -data 66616c7365
  defaults write com.kite.app SUEnableAutomaticChecks -bool NO; defaults write com.kite.app SUAutomaticallyUpdate -bool NO
  open -n "$app" --env SHELL=/bin/zsh "$@" --args -AppleLanguages "(en)" -AppleLocale en_US -ApplePersistenceIgnoreState YES -terms.acceptedVersion "<31303030303030>" >&2
  for i in $(seq 20); do p=$(pid_of "$app"); [ -n "$p" ] && break; sleep 0.5; done
  sleep 3; open -a "$app" "$W/do-tree" >&2; sleep 4; echo "$p"
}
for a in "$W"/apps/*/; do
  n=$(basename "$a"); p=$(launch "$a"Kite.app)
  "$W/bench" drive "$p" 0 calibrate "$W/rows-$n.txt" > "$OUT/calibrate-$n.txt" 2>&1; screencapture -x "$OUT/start-$n.png"; stop "$a"Kite.app
  [ -s "$W/rows-$n.txt" ] || { echo "no rows found in $n"; cat "$OUT/calibrate-$n.txt"; NOROWS=1; }
done
[ -z "${NOROWS:-}" ] || exit 3
begin=$SECONDS; : > "$OUT/rounds.txt"
for round in $(seq $ROUNDS); do for v in "${VARIANTS[@]}"; do
  [ $((SECONDS - begin)) -lt $((MINUTES * 60)) ] || { echo "time is up before round $round $v"; break 2; }
  IFS='|' read -r label app modes flags <<< "$v"; A=$W/apps/$app/Kite.app; log=$OUT/$label-$round.txt; touch "$W/mark"
  # shellcheck disable=SC2086
  p=$(launch "$A" $flags); type before_round >/dev/null 2>&1 && before_round "$label" "$p" "$log"
  "$W/bench" drive "$p" "$DRAGS" "${modes:-none}" "$W/rows-$app.txt" > "$log" 2>&1
  r=$(grep '^RESULT' "$log" || echo "RESULT NOT MEASURED received 0"); ips=""
  case "$r" in *DIED*)
    type after_death >/dev/null 2>&1 && after_death "$label" "$p" "$log"
    for i in $(seq 25); do ips=$(find "$REPORTS" -name 'Kite-*.ips' -newer "$W/mark" | head -1); [ -n "$ips" ] && break; sleep 1; done
    [ -n "$ips" ] && { sleep 1; cp "$ips" "$OUT/$label-$round.ips"; };; esac
  echo "$label|$round|${r#RESULT }" | tee -a "$OUT/rounds.txt"
  [ -n "$ips" ] && python3 -I "$HERE/crash.py" "$OUT/$label-$round.ips" | cut -c1-900 | tee -a "$OUT/crashes.txt"
  [ "$round" = 1 ] && screencapture -x "$OUT/end-$label.png"
  stop "$A"
done; done
python3 -I - "$OUT/rounds.txt" > "$OUT/summary.md" <<'P'
import sys,re,collections
t=collections.OrderedDict()
for l in open(sys.argv[1]):
    n,_,r=l.rstrip().split("|"); x=t.setdefault(n,[0,0,0,0]); x[0]+=1; x[1]+="DIED" in r; x[2]+=int(r.split()[-1]); x[3]+="NOT MEASURED" in r
print("| Variant | Launches | Crashes | Received drops | Not measured |\n| --- | --- | --- | --- | --- |")
for n,x in t.items(): print(f"| {n} | {x[0]} | {x[1]} | {x[2]} | {x[3]} |")
P
cat "$OUT/summary.md"
awk -F'|' '/received [1-9]/{ok++} END{exit !(ok>0)}' "$OUT/rounds.txt"
