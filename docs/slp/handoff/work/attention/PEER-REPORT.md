# PEER REPORT — ATTENTION live checks (PLAN-021 track 3), Peer → Lead, 2026-12-06

Branch `attention` (worktree `/Users/vinh/Documents/GitHub/Kite-attention`), rebased on main 1c8e08dd (0.1.14).
MATRIX.md has a result in every cell.

## Result
- 64 cells: **41 run, all PASS** (A2/A3/A7 C7 after fix F1), 23 pruned (P1–P6 as planned), **0 not run**.
- Hosted pointer rows: all ran and pass (R2/R3 below). Nothing blocks shipping from this track except the Lead's
  call on D1/D2 (design questions, not failures).
- Background runs on the PO's Mac: 5 step files, focus takes 0 in every run.

## Commits (on `attention`, oldest first)
- 62d79c73 feat(live-check): A3.script attention verbs (stubs, cues, board/panel rows, marks, focused tab, A8 timing)
- 43eca254 feat(live-check): background route for the sessions board key; attention background step files
- c69f7ef0 feat(live-check): hosted classic runs get the copy's hook (update relaunch); hub and row-selector verbs
- 74c227bf test(live-check): attention hosted step files
- 560a5ac2 docs(decisions): board key background route; hosted classic runs get the copy hook
- eee76433 test(live-check): quitrelaunch verb; relaunch steps show every restored project; C7 tiles in both rails
- 08a07603 test(sessions-board): A8 same-window row click to focus within 100 ms; bg relaunch steps check the board
- cf9e68c0 **fix(attention): a jump to a tab clears its bell mark and needs-you, also when it was in view already** (F1)
- 27fb7bc3 test(live-check): A8 timing bounds, wrap-proof focus marker, Vietnamese rows, handoff count, hub steps
- 0909b446 docs(decisions): a jump to a terminal tab counts as looking at it (F1)
- 36e9b7a8 test(live-check): h4 waits with an agent-free project shown
- (this report and MATRIX.md: the commit after)

Gate branches pushed (gate/* only): `gate/live-pointer-attention` (R1), `-hub` (R1), `-r2`, `-hub-r2`, `-control`,
`-r3`. Each is one commit on `attention` adding `scripts/live-check/audit3/hosted-steps.txt` (the control commit also
reverts the router line).

## Harness (step 1)
The previous Peer's 4 untracked files were kept after review, with fixes: `AttentionFocusJudge` now judges a marker
in the focused terminal (wrap-proof), the card closed and the terminal shown (selected tab labels are evidence only:
a stub's tab is named by its title, not its `--name`); `AttentionRowsSpec` refused nothing for `=Working` (fixed);
`AttentionReader` reads Vietnamese rows; `InputGate+TimedClick` kept. New: `Audit3Steps+Attention.swift` (stub, cue,
clearcue, attention, expect-board/-panel/-status/-marks/-dock/-label/-focused-tab, openrow/clickrow/panelrow/rowaction
— refused in background mode —, timed-click), `Audit3Steps+Hub.swift` (hubsetup, hubcleanup, openfixture,
quitrelaunch, expect-handoffs), `CopyHookPolicy`, `Timing+Attention`. Tests: `AttentionTests.swift` (rows spec, focus
judge, hook policy). App (DEBUG only): `LiveCheckKeyActions` routes ⌃⌥⌘S in background mode
(`LiveCheckHookTests.sessionsBoardKeyTogglesTheTargetWindowsCard`).

## Runs
Background (`MODE=background audit3/run.sh`, `KITE_TREE` = worktree, evidence in main's `build/evidence/AUDIT3/`):
bg1-layouts 20261206-0509, bg2-windows 0516, bg3-relaunch 0522, bg4-update 0523, bg5-dark-vi 0524 — all PASS,
focus takes 0. Logs: `logs/r3-…`, `r4-…`, `r5-…`.

Hosted (`.github/workflows/live-pointer.yml`, classic, 1024x768):
- R1 47575512419 (h1–h4) / 47575512631 (h5–h8): found F1, the board-order expectation (D1), a wrapped marker, the
  hub's dashboard Send (not on a decision card), vi typing; h4 stopped by the idle guard after a forced quit.
- R2 47578610191: h1 FAIL (A8 single runs only), h2 PASS, h3 PASS, h4 FAIL (expectations: in-view bell, D2).
  47578610216: h5, h6, h7, h8 all PASS.
- F1 control 47578610143 (`gate/live-pointer-attention-control`, router line reverted): h5 FAIL — "status item counts
  3 sessions, 1 needing you (is: … 2 need you)", ⌃⌥⌘N to gamma/beta/alpha lands on the wrong tab.
- R3 47580893572: h4 PASS (C5 quit+relaunch with the Terminate question answered, C6 update relaunch), h1/h2: every
  check passes except single A8 runs over 100 ms.

## Failures
**F1 — a jump does not clear the marks of a tab that was already "in view" (A2/A3/A7 C7).**
Root cause: `App/ViewModels/TerminalTabsViewModel+Bell.swift:updateViewedTab` clears a tab's bell mark only for
tabs that *come into* view, and `+AgentState.swift:noteViewedTabSeen` likewise. With two project windows of the
same frame, the covered window still counts as on screen (AppKit occlusion), so beta was "in view" when its bell
rang; under Reduce Motion (the hosted VM) the bell leaves "Bell rang", which `MenuBarSessionRules` rule 2 reads as
Needs you. The board row click (`TerminalNotificationRouter.open`) brought window and tab forward and focused it,
but nothing cleared the mark: board and status item kept "Needs you", ⌃⌥⌘N went back to beta.
Fix cf9e68c0: `TerminalNotificationRouter.present` calls the new `TerminalTabsViewModel.noteLookedAt(tab)` (bell
mark, needs-you and the notification go). Unit test `TerminalNotificationRouterTests.aJumpClearsTheMarksOfATabThatWasInViewAlready`
fails without the fix (3 issues, verified locally) and passes with it. Live: control 47578610143 fails, R2
47578610216 h5 passes. ADR `docs/decisions/2026-12/2026-12-06-a-jump-to-a-tab-is-a-look.md`.

Harness/step-file errors fixed on the way (not app defects): ⌃⌥⌘S had no background route (ADR
`2026-12-06-live-check-board-key-background-route.md`); the update relaunch needed the hook in hosted classic runs
(ADR `2026-12-06-hosted-classic-runs-get-the-copy-hook.md`); `relaunch` force-quits when the quit question shows, so
no window restores (new `quitrelaunch`, hosted only); AXPress on Terminate answers -25205 while the copy quits
(tolerated); each window's rail lists every project (C7 tiles = 2); only the shown project's tab strip is in AX.

## A8 click-to-result (board row → its terminal focused), hosted VM
Measured as release of the real click → the copy's focus in that terminal, AX polled every 5 ms; reported as the
upper bound (the end of the read that saw it; the reads stall while the copy's main thread works).
| Context | R3 runs (cross-project) | median | R2 runs | median | same-project R3 |
|---|---|---|---|---|---|
| C1 Split | 72.5, 69.9, 103.1 ms | **72.5 ms** | 99.2, 131.2, 98.7 | 99.2 | 77.9, 71.5, 108.2 |
| C2 Tabs | 31.0, 100.4, 94.0 ms | **94.0 ms** | 34.9, 99.5, 89.2 | 89.2 | 86.8, 73.2, 123.1 |
R1 (older poll that read the terminal's whole text every 5 ms, heavier) gave medians 150.1 / 189.5 ms. Medians pass
the 100 ms budget; single runs reach 103–131 ms on the hosted VM (the step file's per-run check flags them). Unit
(timing-budget suite, `SessionsBoardHostedTests`, this Mac): same-window 27 ms (new test, budget 100 ms
`sameWindowClickToFocusBudget`), cross-window 30 ms (existing, budget 500 ms). Not measured with the real pointer on
Apple Silicon (not allowed on the PO's Mac).

## Visible defects / questions for the Lead (not fixed)
- **D1** (design): the board's rows are grouped by project like the menu bar (a group with a waiting row first,
  inside it the waiting rows first), but the board shows no group headers, so an Idle row can sit between two
  "Needs you" rows (R1/R2: gamma Needs you, alpha Idle, beta Needs you). A1's "a waiting session first" holds; a
  flat "all waiting first" order would read better on the header-less board.
- **D2** (design): under Reduce Motion a bell in the tab being looked at leaves "Bell rang", and the board and the
  status item then say "Needs you" for a tab the user is looking at (R2 h4 screenshot: both rows "Needs you" while
  cm is shown). By `MenuBarSessionRules` rule 2 this is as designed; F1 makes it clear on the next jump.
- **D3** (note): a covered window of the same size counts as on screen (AppKit occlusion), so a bell there is not
  "needs you" (flash, or "Bell rang" under Reduce Motion). F1 fixes the jump; the ring itself is unchanged.
- **D4** (note): after an update relaunch a project not shown at launch restores its tab, and resumes its agent,
  only when it is shown (bg4 and R3 h4: 1 resumed, 2 after showing cm2). Works; worth knowing for C6.
- Hand-off file preview in the Vietnamese sheet is English (file content for the coordinator) — likely intended.

## Verified
- `make build` clean; `make test` exit 0 (`logs/make-test.log`, TEST SUCCEEDED 1449 s); harness `swift test`
  attention suites pass; `scripts/check-timing-budget-tags.sh`, `scripts/test-decisions.sh`,
  `scripts/check-app-sources.py` pass. `scripts/gate-local.sh 36e9b7a8`: exit 0 (see the end of this file).

## Not run
Nothing in the matrix. Dock badge: off by default (`terminal.notifiesInBackground`), so every run checks it stays
empty; turning it on would post notifications on the PO's Mac, so the badge's count and clearing rest on the unit
tests (`TerminalAgentStateTests`: the badge counts the tabs needing the user, only while Kite is inactive,
and drops when they are seen).

## Local gate
`scripts/gate-local.sh 36e9b7a8` (the tip before this report): exit 0, record `build/gate-results/36e9b7a87906f202923e490c45963b71bfc0fd5a.txt` in the main checkout.
