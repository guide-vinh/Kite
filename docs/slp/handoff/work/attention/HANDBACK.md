# HANDBACK — PLAN-021 track 3 ATTENTION (Lead → Supervisor, 2026-12-06)

Branch `attention` (worktree `/Users/vinh/Documents/GitHub/Kite-attention`), rebased on main 1c8e08dd (0.1.14).
Detail: `PEER-REPORT.md` (Peer's runs, F1, A8 table) and `MATRIX.md` (a result in every cell).

## What changed
- Harness: A3.script attention verbs (stubs, cues, board/panel rows, marks, focused tab, timed click), hub verbs,
  `quitrelaunch` (hosted only), hosted classic runs launch the copy with its hook; step files
  `scripts/live-check/audit3/steps/attention/` (bg1–bg5 background, h1–h8 hosted).
- App, DEBUG only: live-check hook routes ⌃⌥⌘S in background mode.
- App fix F1 (cf9e68c0): `TerminalNotificationRouter.present` calls the new `TerminalTabsViewModel.noteLookedAt`:
  a jump (board row, menu bar row, ⌃⌥⌘N, dashboard Jump, notification) clears the tab's bell mark and needs-you also
  when the tab already counted as in view (a covered window of the same size; Reduce Motion "Bell rang").
- Tests: `TerminalNotificationRouterTests.aJumpClearsTheMarksOfATabThatWasInViewAlready`, A8 timing-budget test
  (`SessionsBoardHostedTests`, 100 ms named constant), `LiveCheckHookTests`, harness `AttentionTests`.
- ADRs: `docs/decisions/2026-12/2026-12-06-a-jump-to-a-tab-is-a-look.md`,
  `2026-12-06-live-check-board-key-background-route.md`, `2026-12-06-hosted-classic-runs-get-the-copy-hook.md`.

## Ran (Lead re-checked the evidence)
- Matrix: 64 cells = 41 run, all PASS (3 only after F1) · 23 pruned (P1–P6) · 0 not run.
- Background (PO's Mac, secondary screen, copy only): bg1–bg5 PASS, focus takes 0.
- Hosted pointer (gh, verified by me): R2 47578610191 (h1–h4) and 47578610216 (h5–h8, all PASS), R3 47580893572
  (h1, h2, h4 PASS; head 8b53f58f contains final tip 36e9b7a8). Since R2's heads (1ca68d1f, 678a2fdb) only
  `h4-relaunch.steps` changed under App/, steps and harness sources, and h4 re-ran green in R3.
- R2 h1's FAIL is the single-run A8 bound (>100 ms on single runs), not a behaviour failure; h4's R2 FAIL was the
  D2 situation, the step file was changed to wait with an agent-free project shown and passed in R3.
- F1 control: 47578610143 (router line reverted) FAILs "status item counts 3 sessions, 1 needing you (is: … 2 need
  you)"; with the fix h5 PASSes in 47578610216. The unit test fails without the fix (Peer, locally).
- A8 click-to-result, hosted VM, 3 runs, median: Split 72.5 ms, Tabs 94.0 ms (single runs 31–131 ms). Unit: 27 ms
  same window, 30 ms cross window.
- `make test` exit 0 (Peer); `scripts/gate-local.sh 36e9b7a8` exit 0; the gate on the final tip is in the reply.

## Inferred
- Dock badge count and clearing: unit tests only (`TerminalAgentStateTests`); live runs show it stays empty with the
  default setting. Turning the badge on would post notifications on the PO's Mac.
- A8 on Apple Silicon with the real pointer: not measured (not allowed on the PO's Mac); unit numbers are 27–30 ms.

## Not run
- Nothing in the matrix. Hosted pointer rows all ran.

## Visible defects seen
- D1 (design, open): the header-less board keeps the menu bar's per-project grouping, so an Idle row can sit
  between two "Needs you" rows (R1/R2: gamma Needs you, alpha Idle, beta Needs you).
- D2 (design, as specified): under Reduce Motion a bell in the tab being looked at leaves "Bell rang", which the
  board and status item show as "Needs you" (`MenuBarSessionRules` rule 2); F1 clears it on the next jump.
- Notes: a covered window of the same size counts as on screen (AppKit occlusion); after an update relaunch a
  project not shown at launch resumes its agent only once shown (works). The Vietnamese hand-off sheet previews
  the English file content (the file is for the coordinator; intended).

## Decisions needed
- D1: change the board to a flat "every waiting row first" order? It changes the approved G3 order shared with the
  menu bar (FR-TERM-84), so it is the PO's call. Lead's recommendation: yes for the board only (it has no headers),
  keep the menu bar as is.
- D2: keep (Lead's recommendation): it follows the specified rule and F1 clears it on a jump.
- Remote gate branches pushed: `gate/live-pointer-attention`, `-hub`, `-r2`, `-hub-r2`, `-control`, `-r3`. Delete
  after merge? (remote branches: asking first.)
