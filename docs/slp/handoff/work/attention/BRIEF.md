# BRIEF — PLAN-021 track 3 ATTENTION (Supervisor, 2026-12-06)

Goal: prove with live checks that the attention features work for a user, fix what fails.
Features (already on main): sessions board (App/AppEnvironment+SessionsBoard.swift, SessionsBoardViewModel,
SessionsBoardCardViewModel+Actions), ⌃⌥⌘N (next session needing attention), coordinator hand-off
(HubHandoffViewModel, AppEnvironment+HubHandoff), Hub dashboard, menu-bar sessions.
Budget ~55M tokens; stop and report at 120%.

Read first: docs/slp/handoff/BRIEF-CHECKLIST.md (mandatory), CLAUDE.md, scripts/live-check/Sources/LiveCheckCore/HelpText.swift,
docs/slp/handoff/2026-12-05-crossmode.md (how the last audit was done).

Scope:
1. Scenario matrix first (docs/slp/handoff/work/attention/MATRIX.md): each feature × containers it touches ×
   Split / Tabs / split pane / full screen / relaunch / update / second window / dark / VI. Every cell is run,
   pruned with a reason, or NOT RUN with a reason.
2. Live checks (A3.script steps under scripts/live-check/audit3/steps/ or new LC check ids) for:
   board shows a session that needs attention; click a card → that tab focused and visible (host container
   revealed); ⌃⌥⌘N cycles attention sessions across windows/projects; hand-off from coordinator lands in the
   right project tab; badge/menu-bar counts clear after the user looks.
3. Click-to-result < 100 ms: measure (signpost or harness timing), 3 runs, report median; a timing test in the
   timing-budget suite if it is not there.
4. Every failure: root cause, fix, unit test, and a control run WITHOUT the fix that fails.
5. Real pointer rows: run in background mode where possible; pointer-only rows through the hosted run
   (push gate/live-pointer-attention, .github/workflows/live-pointer.yml). None may ship "not run".

Not in scope: new features, redesigns, Hub folder/agent-tổng work.

Rules (binding): test windows on the SECONDARY screen only (KITE_LIVE_CHECK_SCREEN default); never activate,
send keys or osascript to the PO's apps; never touch com.kite.app or its defaults; only the copy
com.kite.app.agentcheck; no pkill/killall, kill recorded PIDs only; heavy.lock via the harness only; agents run
stub claude/codex only; no new dependencies; never git add -A/-u/commit -a; push gate/* only; ADR per decision
under docs/decisions/2026-12/; long jobs detached (python3 subprocess start_new_session). Work in a worktree
branch `attention` off main dd59a059 (or newer main). Run `scripts/gate-local.sh` before hand-back.

Done: MATRIX.md complete, all rows PASS (hosted pointer rows included), gate record green on the branch tip,
handback at docs/slp/handoff/work/attention/HANDBACK.md (Ran / Inferred / Not run / visible defects / decisions).
