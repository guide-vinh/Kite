# PEER BRIEF — ATTENTION live checks (PLAN-021 track 3). Lead → Peer, 2026-12-06

You are the only Peer of the ATTENTION Lead. Worktree: `/Users/vinh/Documents/GitHub/Kite-attention`, branch
`attention` (off main dd59a059). Work ONLY there. A `make release` (0.1.14) may be running in the main checkout
`/Users/vinh/Documents/GitHub/Kite`: never touch main's working tree, its `build/` release output, or tags. The shared
`build/heavy.lock` in main is taken only through the harness scripts (`audit3/run.sh` waits for it).

Read first (all in the worktree):
- `docs/slp/handoff/work/attention/BRIEF.md` (the Supervisor's brief), `BRIEF-CHECKLIST.md`, `MATRIX.md` (the plan
  you execute: every cell gets a result), `CLAUDE.md`.
- `scripts/live-check/Sources/LiveCheckCore/HelpText.swift` (harness modes), `scripts/live-check/audit3/run.sh`,
  `scripts/live-check/audit3/hosted-a3.sh`, `scripts/live-check/hosted-pointer.sh`, `.github/workflows/live-pointer.yml`.
- The A3.script engine: `scripts/live-check/Sources/KiteLiveCheck/Checks/Audit3/*.swift` (verbs listed at the top of
  `Audit3Steps.swift` and `Audit3Steps+CrossMode.swift`); example step file
  `scripts/live-check/audit3/steps/crossmode/b1-layouts.steps`; how the CROSSMODE audit ran them:
  `/Users/vinh/Documents/GitHub/Kite/docs/slp/handoff/work/crossmode/run-bg.sh` (read-only) and the hosted list
  convention on `git show --stat origin/gate/live-pointer-basics` / `origin/gate/live-pointer-crossmode`.
- Stub agents and cues: `LiveCheckCore/AgentStubCue.swift` (`wait` = permission question + bell = "Needs you"),
  `AgentStubScript.swift`, `KiteLiveCheck/Checks/HubDashSetup.swift` + `HubDashCheck.swift` (hub fixture, stub as
  coordinator, cue file), `L2MenuBar*` checks (menu bar panel rows), `TerminalBellCheck`/`TerminalRailBellCheck`.
- App side: `App/AppEnvironment+SessionsBoard.swift`, `App/ViewModels/SessionsBoardViewModel.swift`,
  `SessionsBoardCardViewModel(+Actions).swift`, `App/Services/TerminalNotificationRouter.swift`,
  `App/AppEnvironment+HubHandoff.swift`, `App/ViewModels/HubHandoffViewModel.swift`,
  `App/AppEnvironment+HubDashboard.swift`, `App/ViewModels/TerminalTabsViewModel+Bell.swift`, `MenuBarIconState`,
  `App/Services/AppKitDockBadge.swift`. Keys: ⌃⌥⌘S board, ⌃⌥⌘N next session that needs you, ⌃⌥⌘D dashboard.

## Goal
Prove, with live checks a user would recognise, that the attention features work in every MATRIX.md cell marked
bg / H / U; fix what fails. Not in scope: new features, redesigns, Hub folder work.

## Work, in order (commit after each step; Conventional Commits; never `git add -A/-u`, never `commit -a`)
1. **Harness verbs** (A3.script, `Audit3Steps+Attention.swift`, one type per file, ≤300 lines, with LiveCheckCore unit
   tests for any pure logic): at least `cue <stub name> <busy|idle|wait|quit>` (write the stub's cue file; look at how
   `UpdateRelaunchDriver.startStub` / `HubDashSetup.cue` find it), a way to start ≥2 stub agent sessions in ≥2
   fixture projects (reuse `startstub` / New AI Session with the fixture shell), `expect-row`/readout of the board
   card and the menu bar panel rows (order, state text), `expect-focused-tab <name>` (selected tab + its terminal has
   the keyboard + its host container visible: panel shown in Split, editor area/pane in Tabs), counts of the menu
   bar icon state / rail tile mark / pill mark, and a **timing verb** that measures press → expected focus (poll AX
   at ≤5 ms, report ms). Hook keys in background mode go through the copy's command channel (`key` already does).
2. **Background runs** (PO's Mac, secondary screen, `MODE=background scripts/live-check/audit3/run.sh <steps>` with
   `KITE_TREE=/Users/vinh/Documents/GitHub/Kite-attention`): the bg cells of MATRIX (A1 C1 C2 C5 C6 C7 C8, A4 C8,
   A7 C5 C6). Put step files under `scripts/live-check/audit3/steps/attention/`. Every step that would activate the
   copy (opening a row, ⌃⌥⌘N, Jump, Send) is NOT allowed in background: it calls `NSApp.activate()` and would take
   the PO's focus. The run's "focus takes" must be 0; if it is not, stop and report.
3. **Hosted runs** (H cells): step files listed one per line in `scripts/live-check/audit3/hosted-steps.txt` on a
   branch `gate/live-pointer-attention` (a commit on top of `attention`; that list file only on the gate branch, as
   the basics/crossmode gate branches did), `git push origin gate/live-pointer-attention` (push gate/* ONLY, never
   main or attention). Watch with `gh run list --branch gate/live-pointer-attention` / `gh run watch <id>` run in
   the background; download evidence with `gh run download`. Each step file stays under 600 s (A3_STEP_LIMIT_S);
   split by context. The hosted display is 1024x768, one screen. A8: 3 runs per context, report the median.
4. **Every failure**: root cause (file:line), fix in App (rules of CLAUDE.md §3–6: no singletons, constants named,
   strings localized EN+VI, typed errors, no force unwraps), a unit test that fails without the fix, and a **control
   run of the live check WITHOUT the fix that fails** (e.g. push `gate/live-pointer-attention-control` with the fix
   reverted, or a bg run with `KITE_TREE` at a commit without the fix). Record each decision as an ADR file
   `docs/decisions/2026-12/2026-12-06-<slug>.md` from `docs/decisions/template.md`.
5. **A8 timing test** in the timing-budget suite if none covers board row → focused tab: look at
   `AppTests/ListRowClickLatencyHostedTests.swift` (`.tags(.timingBudget), .runsTimingBudget`); budget 100 ms
   as a named constant.
6. After each step `make build` and the relevant tests must pass (`make test` before your final hand-back; run long
   jobs detached: `python3 -c 'import subprocess;subprocess.Popen([...], start_new_session=True, stdout=..., stderr=...)'`
   and poll its log file, never `pgrep -f`).

## Safety rules (binding; a breach stops the work)
- Test windows on the SECONDARY screen only (harness default `KITE_LIVE_CHECK_SCREEN`); never change that.
- Never activate, send keys/clicks or osascript to any of the PO's apps; never touch `com.kite.app` or its defaults,
  never run `open -b com.kite.app`; only the harness copy `com.kite.app.agentcheck`.
- No `pkill`/`killall`/`kill` by pattern: kill only PIDs you started and recorded.
- Agents: stub claude/codex only (the harness's), never the real CLIs. No network calls from the app.
- Real pointer / real keys ONLY on the hosted runner (classic mode). On this Mac: background mode only. Do not run
  `idle-window.sh` or classic mode here.
- No new dependencies. Never `git add -A/-u`, never `commit -a`. Push `gate/*` branches only.
- Report anything visibly wrong on the screens you touch (screenshots, AX readouts), even outside scope.

## Hand-back
Write `docs/slp/handoff/work/attention/PEER-REPORT.md` (ignored folder: commit it with `git add -f`) with: commits,
MATRIX.md updated with a result in every cell (PASS + evidence path / run id, FAIL Fn → fix, P, N + reason), failures
F1..Fn (root cause, fix commit, unit test, control run id and its failing line), A8 numbers (3 runs, median, per
context), visible defects seen, ADRs written, anything NOT RUN and why. Then reply in at most 8 lines. If a hosted
pointer row cannot run, say so explicitly: it blocks shipping and the Lead must know. If you hit ~35M tokens, stop at a
clean commit and hand back what you have.
