# ATTENTION matrix (PLAN-021 track 3, Lead, 2026-12-06)

Rows are features, columns are contexts. A cell holds the PLAN (how it will be proven) until it is run; the Peer
replaces each planned cell with its RESULT: `PASS <evidence>`, `FAIL Fn` (then `PASS <evidence>` after the fix),
`P<n>` (pruned, reason below) or `N <reason>` (not run).

Planned methods:
- **bg**: A3.script step file (or AT.* check) in `--mode background` on the PO's Mac, secondary screen, copy
  `com.kite.app.agentcheck` only. Only for steps that never activate the copy: opening a board row, ⌃⌥⌘N, Jump to
  Session and Send to Coordinator all call `NSApp.activate()` (`TerminalNotificationRouter.present`), so in background
  mode they would take the PO's focus. They go to **H**.
- **H**: hosted runner (`gate/live-pointer-attention`, `.github/workflows/live-pointer.yml`, classic mode, real
  pointer and keys, frontmost copy, 1024x768 single display).
- **U**: unit / hosted XCTest-style test in `AppTests` (timing-budget suite for A8).

## Containers and state (BRIEF-CHECKLIST "Thinking")

Containers the features move, show or read:
- Sessions board card (⌃⌥⌘S, Window > AI Sessions): a card over the key project window; closes before jumping.
- Terminal tool window (bottom panel, Split layout) and the editor area (Tabs layout, or a terminal moved there,
  left or right pane): `TerminalNotificationRouter.open` must show the tab's own host (ContainerReveal, CROSSMODE F13).
- Maximize Terminal (hides the editor area) and editor-area maximize: a jump to an editor-area tab while the terminal is
  maximized must show it.
- Project window holding several projects (rail): the target project becomes active in its window.
- Several windows, full-screen Space: the target window comes forward (`bringForward`).
- Menu bar status item panel (same rows, same router).
- Coordinator hub window + its dashboard (⌃⌥⌘D): Jump to Session, Send to Coordinator / Answer in Coordinator.
- Dock badge and menu bar icon state (`MenuBarIconState`), rail tile mark, terminal pill mark.

State inventory:
| State | Survives relaunch? |
|---|---|
| needs-you / bell marks | no, by design (crossmode P6, `TerminalTabsViewModel+Bell`); after relaunch the counts must start at 0 |
| agent tabs (auto-resume) | yes (AR); board must list resumed tabs with live targets (tab ids after restore) |
| board card open/closed | no (transient card, like Quick Open) |
| `lastJumped` of ⌃⌥⌘N | no (in-memory cursor) |
| dashboard shown/hidden | as HUBV2 decided (not changed here) |

Interactions on the same views/state: tab select/close/move, Maximize Terminal, editor split panes, ⌘` project
cycle, bell flash, menu bar panel, Review (G2), quit question, full screen.

## Rows

- A1 board lists a waiting session first ("Needs you"), across projects
- A2 board row click / ↩ → that tab selected, its host container shown, its terminal focused, card closed
- A3 ⌃⌥⌘N cycles waiting sessions oldest first, across projects and windows; nothing waits → no-op
- A4 menu bar panel row → same as A2
- A5 Hub dashboard Jump to Session → the right project, window and tab
- A6 Send to Coordinator (hand-off) → handoff file in the hub, pointer typed (no Return) in the hub's coordinator tab
- A7 marks clear after the user looks: pill, rail tile, board row state, menu bar icon, Dock badge
- A8 click-to-result < 100 ms (board row → tab focused), 3 runs, median

Contexts: C1 Split · C2 Tabs · C3 tab in the right editor pane · C4 full screen · C5 quit+relaunch ·
C6 update relaunch · C7 second window · C8 dark + Vietnamese

Results (Peer, 2026-12-06). Hosted runs: R1 = 47575512419 / 47575512631 (first, before F1), R2 = 47578610191 (Split,
Tabs, right pane, full screen, relaunches) and 47578610216 (windows, hub, dark+vi), R3 = 47580893572 (relaunches
again, Split and Tabs again for A8). F1 control run (fix reverted): 47578610143 (h5 fails as R1 did). Background runs: `build/evidence/AUDIT3/<folder>` in the main checkout, logs in
`logs/`. Step files: `scripts/live-check/audit3/steps/attention/`.

| Row | C1 Split | C2 Tabs | C3 right pane | C4 full screen | C5 relaunch | C6 update relaunch | C7 2nd window | C8 dark+vi |
|---|---|---|---|---|---|---|---|---|
| A1 board lists waiting | PASS bg1 0509; h1 R2 | PASS bg1 0509; h2 R2 | P2 | PASS h3 R2 | PASS bg3 0522 | PASS bg4 0523 | PASS bg2 0516; h5 R2 | PASS bg5 0524 |
| A2 row click → tab | PASS h1 R2 | PASS h2 R2 | PASS h2 R2 | PASS h3 R2 | PASS h4 R3 (quitrelaunch, Resume) | PASS h4 R3 | FAIL F1 → PASS h5 R2 | P1 |
| A3 ⌃⌥⌘N cycle | PASS h1 R2 | PASS h2 R2 | PASS h2 R2 | PASS h3 R2 | PASS h4 R3 | PASS h4 R3 | FAIL F1 → PASS h5 R2 | P1 |
| A4 menu bar row | PASS h1 R2 | P3 | P3 | PASS h3 R2 | P4 | P4 | PASS h5 R2 | PASS h8 R2 (hosted: status item not readable in bg) |
| A5 dashboard Jump | PASS h6 R2 | PASS h6 R2 | P3 | P5 | P4 | P4 | PASS h7 R2 | P1 |
| A6 Send to Coordinator | PASS h6 R2 | PASS h6 R2 | P3 | P5 | P4 | P4 | PASS h7 R2 | PASS h8 R2 (sheet texts) |
| A7 marks clear on look | PASS h1 R2 | PASS h2 R2 | PASS h2 R2 | PASS h3 R2 | PASS bg3 0522 (start at 0) | PASS bg4 0523 (start at 0) | FAIL F1 → PASS h5 R2 | P1 |
| A8 click latency | PASS median 72.5 ms (R3: 72.5, 69.9, 103.1); U 27 ms | PASS median 94.0 ms (R3: 31.0, 100.4, 94.0); U 27 ms | P6 | P6 | P6 | P6 | P6 | P6 |

## Prunes
- **P1**: language and appearance change only texts and colours; the row's own texts are proven in A1/A4/A6's C8
  cells, colours by the render matrix. The routing code reads neither.
- **P2**: the board lists rows from `registry.menuBarProjects`, which does not read where a tab is hosted; C1 vs C2 already
  cover panel vs editor-area hosts for the listing. (A2/A3/A7 do run C3: reveal and seen depend on the pane.)
- **P3**: A4/A5/A6 call the same `TerminalNotificationRouter.open/reveal` as A2; the host-container variants are A2's
  C2/C3 cells. Their own UI (panel, dashboard, sheet) does not change with the layout.
- **P4**: nothing of the row is saved across launches (panel, dashboard rows are read live from files and tabs,
  handoff is a one-shot action); A1/A2/A3 C5/C6 cover the resumed tabs' targets the row routes to.
- **P5**: full screen changes only the window frame (`FullScreenFrameKeeper`); the dashboard and sheet live inside the
  hub window; A2/A3 C4 cover bringing a full-screen window forward.
- **P6**: latency is the same code path in every other context (router + focus move); measured in C1 and C2 only,
  where the host differs (panel vs editor area).

## Size (result)
- 64 cells: 41 run, all PASS (3 after the F1 fix: A2/A3/A7 C7), 23 pruned (P1-P6), 0 not run. A4 C8 moved from bg to
  hosted (the copy's status item is not readable in background mode on the PO's Mac).

## Size (planned)
- Cells: 8 rows x 8 contexts = 64. Planned run: 41 (bg 9, H 32 incl. A8 H+U). Pruned: 23. Not run: 0.
