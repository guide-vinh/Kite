# The live-check hook opens the sessions board in background mode
- **Date:** 2026-12-06
- **Author:** ATTENTION Peer (PLAN-021 track 3), recorded by the Peer

- **Context:** The ATTENTION background cells (MATRIX A1 C1 C2 C5 C6 C7 C8) read the sessions board's card. In
  background mode the copy is never active, so a ⌃⌥⌘S stroke through the live-check hook reached SwiftUI's menu with
  no key window and the hook answered "showSessionsBoard: no background route" (run r1, 2026-12-06 05:00): nothing
  could open the card without taking the PO's focus.
- **Decision:** `LiveCheckKeyActions` (DEBUG only) runs the menu item's own call for `.showSessionsBoard`:
  `workspace.sessionsBoardCard.toggle(rows: boardRows())` on the target window's workspace, the rows from
  `SessionsBoardViewModel.rows` (wired in `AppEnvironment+LiveCheck.swift`). Nothing is activated; the card closes
  by the same key. Test: `LiveCheckHookTests.sessionsBoardKeyTogglesTheTargetWindowsCard`.
- **Alternatives considered:** AXPress on Window > AI Sessions (does nothing without a key window, like the key);
  running the board cells hosted only (the brief asks for background runs where possible, and the hosted runner's
  time is scarce).
- **Consequences:** Opening a row (or ⌃⌥⌘N) still activates the copy and stays hosted only; the A3.script verbs
  `openrow`, `panelrow`, `rowaction` refuse in background mode.
