#!/bin/bash
# HOSTEDPTR: the idle-window live checks (idle-window.sh: DT.pointer IW.chatdrop SP.edge TT.imagelink, then C D I L M N
# L2.term.keys TT.fullscreen TT.fsrestore IW.cycle IW.edit IW.ctx IW.term IW.hunk SP.keys, classic mode, real pointer and real keys) on a GitHub-hosted macOS runner, for
# .github/workflows/live-pointer.yml (ADR 2026-12-05-hosted-real-pointer-checks). Nothing else blocks on it.
#
# The runner is a throwaway VM with a console GUI session that nobody touches (docs/slp probe 2026-12-05), so the
# PO-idle guards are off: no touch watch, no 20 s idle wait. The time limits per part, the front-app guard and the
# screen-lock guard of idle-window.sh stay on. The copy (com.kite.app.agentcheck), its fixtures (invented names, made
# under the runner's temp folder by the harness) and the agent stubs are the harness's own; no claude or codex CLI is
# installed or called.
#
# Evidence goes to $HOSTED_EVIDENCE_DIR (default <checkout>/build/hosted-evidence): the harness folders (results.md,
# results.txt, per-check window PNGs, logs), the dragtabs trace and summary.txt. The workflow uploads that folder as a
# public artifact, so it is scrubbed first: any file naming a home folder other than this runner user's is removed
# and listed in summary.txt.
#
# Refuses to run anywhere but a GitHub-hosted runner (RUNNER_ENVIRONMENT=github-hosted): on a person's Mac the real
# pointer would move under their hand; use idle-window.sh there. Exit: 0 the checks ran, also when rows failed or a part
# stopped, and when the step list names a step file that does not exist (verdict.txt and failures.txt hold them); 3
# refused, no console session or no setup.
set -uo pipefail

say() { echo "hosted-pointer: $*"; }

if [ "${RUNNER_ENVIRONMENT:-}" != "github-hosted" ] || [ "${GITHUB_ACTIONS:-}" != "true" ]; then
    echo "hosted-pointer: refusing: not a GitHub-hosted Actions runner; on a Mac use idle-window.sh" >&2
    exit 3
fi

# HARNESSSTUCK (ADR 2026-12-11-hosted-focus-loss-costs-one-row): the hosted flag, set here only, after the refusal
# above. With it (and the runner variables) the harness re-activates the copy after a focus loss and runs that row again
# once, a copy still behind another app makes only that row NOT RUN (HostedRunner, FocusRecoveryPolicy), and
# idle-window.sh goes on after a stopped part. Never set on a person's Mac (TESTFOCUS: the copy is not activated there).
export KITE_LIVE_CHECK_HOSTED=1
# The harness's hosted focus recovery (Timing.hostedFocusWaitLimit plus one re-activation) ends well inside this.
export IDLE_FRONT_GRACE_S=${IDLE_FRONT_GRACE_S:-60}

HERE=$(cd "$(dirname "$0")" && pwd)
WORKTREE=$(git -C "$HERE" rev-parse --show-toplevel) || { echo "hosted-pointer: not inside a checkout" >&2; exit 3; }
MAIN=$(dirname "$(git -C "$WORKTREE" rev-parse --path-format=absolute --git-common-dir)")
OUT=${HOSTED_EVIDENCE_DIR:-"$WORKTREE/build/hosted-evidence"}
mkdir -p "$OUT"

# Session facts: fail early, with a readable reason, when the image lost its console session or its grants.
who | grep -q console || { echo "hosted-pointer: no console GUI session on this runner" >&2; exit 3; }
say "display: $(system_profiler SPDisplaysDataType 2> /dev/null | grep -m1 Resolution || echo 'not reported')"
say "macOS $(sw_vers -productVersion), user $(id -un)"

# GitHub's images can have the crash reporter off; on, in this throwaway VM, so a copy that dies leaves a report.
launchctl enable "gui/$(id -u)/com.apple.ReportCrash" 2> /dev/null || true
launchctl bootstrap "gui/$(id -u)" /System/Library/LaunchAgents/com.apple.ReportCrash.plist 2> /dev/null || true
say "crash reporter: $(launchctl print "gui/$(id -u)/com.apple.ReportCrash" 2> /dev/null | grep -m1 state || echo 'not loaded')"

# The runner account's shell is bash 3.2 (deprecation banner, no Kite shell integration), the PO's and the default
# macOS shell is zsh. Since AUDIT3 every launch of the copy runs the harness's fixture shell (the system zsh with its
# own ZDOTDIR, CopyShellGuard), which replaced the earlier SHELL=/bin/zsh override (run 47370449177). zsh's default
# prompt holds the runner's ~70 character host name, which wraps typed commands at the 1024 pt window's width
# (IW.term, run 47372839078), so the fixture's .zshrc gets a short prompt (FixtureShellWriter.promptVariable), and so
# does ~/.zshrc for any zsh the harness starts itself (it also keeps zsh's new-user menu away).
echo "PROMPT='%1~ %# '" >> "$HOME/.zshrc"
export KITE_LIVE_CHECK_COPY_PROMPT='%1~ %# '
export SHELL=/bin/zsh # checks that name the expected shell read the harness's SHELL

# CROSSMODE: HOSTED_A3_LIST (a list of A3.script step files, relative to the checkout) runs those step files in
# classic mode instead of the idle-window checks (audit3/hosted-a3.sh); unset, the idle-window checks run as before.
# AUDIT3 rows (BASICS): without HOSTED_A3_LIST, a gate/live-pointer* branch may carry audit3/hosted-steps.txt, one
# step file per line (paths relative to scripts/live-check/audit3); idle-window.sh then runs those A3.script files
# instead of its own checks. A line "standard" in that list runs its own checks too, after the step files, in the same run.
# A step file a list names that does not exist (and a list file that does not exist) is a fault of the list, not of the
# runner: hosted-step-list.sh gives it a NOT RUN row with the reason in $LISTED, merged into the evidence below; the
# step files that exist still run, and the job stays green (ADR 2026-12-10-gate-job-green-when-it-ran).
HOSTED_A3_LIST=${HOSTED_A3_LIST:-}
A3_LIST="$HERE/audit3/hosted-steps.txt"
LISTED=$(mktemp -d) || { echo "hosted-pointer: mktemp failed" >&2; exit 3; }
status=0
if [ -n "$HOSTED_A3_LIST" ] && [ ! -f "$WORKTREE/$HOSTED_A3_LIST" ]; then
    "$HERE/hosted-step-list.sh" "$WORKTREE/$HOSTED_A3_LIST" "$WORKTREE" "$LISTED" > /dev/null
    : > "$OUT/idle-window.log"
elif [ -n "$HOSTED_A3_LIST" ]; then
    "$HERE/audit3/hosted-a3.sh" "$WORKTREE/$HOSTED_A3_LIST" 2>&1 | tee "$OUT/idle-window.log"
    status=${PIPESTATUS[0]}
else
    run_idle=1
    if [ -f "$A3_LIST" ]; then
        IDLE_A3_STEPS=$("$HERE/hosted-step-list.sh" "$A3_LIST" "$HERE/audit3" "$LISTED" | tr '\n' ' ')
        export IDLE_A3_STEPS
        IDLE_A3_STANDARD=0
        if grep -qx standard "$A3_LIST"; then IDLE_A3_STANDARD=1; fi
        export IDLE_A3_STANDARD
        say "standard list after the step files: $IDLE_A3_STANDARD"
        # A step file may quit the copy on purpose (⌘Q rows): Finder then holds the front until the part ends. This VM
        # has no person to protect, so the front-app guard waits longer here than on a PO's Mac (IDLE_FRONT_GRACE_S above).
        say "A3 step files: ${IDLE_A3_STEPS:-none that exist}"
        # Keyboard navigation (System Settings > Keyboard), on in this throwaway VM only: the AUDIT3 Tab-walk rows
        # judge which controls take the focus, as a keyboard user sees them.
        defaults write NSGlobalDomain AppleKeyboardUIMode -int 2
        # No step file of the list exists and no "standard" line: nothing to run (an empty IDLE_A3_STEPS would run the
        # standard checks).
        [ -n "$IDLE_A3_STEPS" ] || [ "$IDLE_A3_STANDARD" -eq 1 ] || run_idle=0
    fi
    if [ "$run_idle" -eq 1 ]; then
        IDLE_TOUCH_WATCH=0 IDLE_NEEDED_MS=${IDLE_NEEDED_MS:-1000} IDLE_WAIT_LIMIT_S=${IDLE_WAIT_LIMIT_S:-120} \
            IDLE_LOCK_WAIT_S=0 "$HERE/idle-window.sh" 2>&1 | tee "$OUT/idle-window.log"
        status=${PIPESTATUS[0]}
    else
        : > "$OUT/idle-window.log"
    fi
fi

# The evidence folder idle-window.sh printed last ("evidence: <folder>").
EVID=$(sed -n 's/^evidence: //p' "$OUT/idle-window.log" | tail -1)
if [ -n "$EVID" ] && [ -d "$EVID" ]; then
    cp -R "$EVID"/. "$OUT/"
else
    say "no evidence folder from idle-window.sh"
fi
if [ -f "$LISTED/requested.txt" ]; then
    cat "$LISTED/requested.txt" >> "$OUT/requested.txt"
    cp -R "$LISTED"/a3-* "$OUT/"
fi
rm -rf "${LISTED:?}"
# Before the scrub below, which may remove a results.txt. No evidence: no requested rows, which is red.
verdict=0
python3 -I "$HERE/pointer-verdict.py" "$OUT" "$status" > "$OUT/verdict.txt" || verdict=$?
cat "$OUT/verdict.txt"
if [ "$verdict" -ne 0 ]; then
    # The runner's own desktop (no person's content), to see what was on screen when a check failed or a part stopped.
    screencapture -x "$OUT/screen-at-end.png" || say "screencapture failed"
fi

# BOARDCLICK: the copy's own timing of each jump to a terminal tab (FocusJumpTimer, Debug: numbers only), to set
# beside the A8 lines the harness measured from outside.
/usr/bin/log show --last 2h --style compact \
    --predicate 'subsystem BEGINSWITH "com.kite.app.agentcheck" AND eventMessage CONTAINS "Focus jump"' \
    > "$OUT/focus-jumps.txt" 2>&1 || say "log show failed"
# TITLEZOOM4: the copy's title-band double clicks (TitlebarDoubleClickTrace, Debug: point, hit, action name, handled)
# and who resized or minimized a window right after one.
/usr/bin/log show --last 2h --style compact \
    --predicate 'subsystem BEGINSWITH "com.kite.app.agentcheck" AND eventMessage CONTAINS "Title double click"' \
    > "$OUT/title-double-clicks.txt" 2>&1 || say "log show failed"

# GITSTATUSHANG: the copy's Changes panel connection and refresh lines and its git command start and end lines
# (GitPanelTrace, GitCommandTrace, Debug: subcommand names, states and times only), to see where a first status waits.
/usr/bin/log show --last 2h --style compact \
    --predicate 'subsystem BEGINSWITH "com.kite.app.agentcheck" AND (eventMessage BEGINSWITH "Git panel" OR
        eventMessage BEGINSWITH "git ")' \
    > "$OUT/git-trace.txt" 2>&1 || say "log show failed"

# A copy that died: its crash report (the reporter writes it some seconds later) and what the system logged about it.
if [ "$verdict" -ne 0 ]; then
    sleep 20
    for report in "$HOME/Library/Logs/DiagnosticReports"/KiteAgentCheck* /Library/Logs/DiagnosticReports/KiteAgentCheck*; do
        [ -f "$report" ] || continue
        cp "$report" "$OUT/"
        say "CRASH REPORT: $(basename "$report")"
    done
    /usr/bin/log show --last 15m --style compact --predicate '(eventMessage CONTAINS "agentcheck" AND
        (process == "launchd" OR process == "ReportCrash" OR process == "runningboardd" OR process == "kernel")) OR
        (process == "KiteAgentCheck" AND messageType >= 16)' > "$OUT/copy-system-log.txt" 2>&1 || say "log show failed"
fi

# Public artifact: drop any file that names another home folder (a build path from a developer's Mac would).
own_home="/Users/$(id -un)"
{
    cat "$OUT/verdict.txt"
    echo "harness exit: $status (0 no check failed, 1 a check failed, 2 stopped, 3 setup)"
    sed -n '/^================ IDLE WINDOW/,$p' "$OUT/idle-window.log"
} > "$OUT/summary.txt"
while IFS= read -r file; do
    if grep -aoE '/Users/[A-Za-z0-9._-]+' "$file" | grep -qv "^$own_home\$"; then
        rm -f "$file"
        echo "scrubbed (names another home folder): ${file#"$OUT"/}" >> "$OUT/summary.txt"
    fi
done < <(find "$OUT" -type f ! -name summary.txt ! -name verdict.txt ! -name '*.png')
say "main checkout $MAIN; evidence copied to $OUT"
# The rows are the result, not the job's colour (PO 2026-12-09, ADR 2026-12-09-live-pointer-job-green-when-it-measured):
# failures.txt lists every FAIL and NOT RUN row for the reader and for scripts/handover-check.sh, which refuses them.
# A check that failed (1) or a part that stopped on the way (2, its rows NOT RUN) is a result, logged there. Any other exit
# (no setup, 3) means nothing was measured; the workflow records it as `not run: live checks: ...` and stays green (ADR
# 2026-12-10-gate-job-green-when-the-workflow-started).
grep -E '^(FAIL|NOT RUN) ' "$OUT/verdict.txt" > "$OUT/failures.txt" || true
case "$status" in
    0 | 1 | 2) exit 0 ;;
    *) exit "$status" ;;
esac
