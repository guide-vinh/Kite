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

| Row | C1 Split | C2 Tabs | C3 right pane | C4 full screen | C5 relaunch | C6 update relaunch | C7 2nd window | C8 dark+vi |
|---|---|---|---|---|---|---|---|---|
| A1 board lists waiting | bg | bg | P2 | H | bg | bg | bg | bg |
| A2 row click → tab | H | H | H | H | H | H | H | P1 |
| A3 ⌃⌥⌘N cycle | H | H | H | H | H | H | H | P1 |
| A4 menu bar row | H | P3 | P3 | H | P4 | P4 | H | bg (texts) |
| A5 dashboard Jump | H | H | P3 | P5 | P4 | P4 | H | P1 |
| A6 Send to Coordinator | H | H | P3 | P5 | P4 | P4 | H | H (sheet texts) |
| A7 marks clear on look | H | H | H | H | bg (start at 0) | bg (start at 0) | H | P1 |
| A8 click latency | H+U | H+U | P6 | P6 | P6 | P6 | P6 | P6 |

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

## Size (planned)
- Cells: 8 rows x 8 contexts = 64. Planned run: 41 (bg 9, H 32 incl. A8 H+U). Pruned: 23. Not run: 0.
