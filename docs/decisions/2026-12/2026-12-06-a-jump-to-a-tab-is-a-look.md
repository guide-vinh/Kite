# A jump to a terminal tab counts as looking at it
- **Date:** 2026-12-06
- **Author:** ATTENTION Peer (PLAN-021 track 3), recorded by the Peer

- **Context:** Hosted live run 47575512631 (ATTENTION h5, two project windows, C7): beta's bell rang while its
  window sat behind another window of the same frame. AppKit still counted that window as on screen, so the tab was
  "in view"; with the runner's Reduce Motion the bell left the "Bell rang" mark (no flash), which the sessions board
  and the menu bar read as Needs you (`MenuBarSessionRules` rule 2). A board row click brought the window and the tab
  forward, focused, but the mark stayed: marks are cleared only for a tab that comes into view
  (`TerminalTabsViewModel.updateViewedTab`, newcomers) or on typing, and this tab never left the view. The board kept
  "Needs you", the status item kept "1 needs you", and Next Session That Needs You went back to it instead of doing
  nothing (MATRIX A3/A7 C7 failed).
- **Decision:** `TerminalNotificationRouter.present` (open, review, reveal: notification click, board and menu bar
  rows, Next Session That Needs You, dashboard Jump to Session, Send to Coordinator's reveal) calls
  `TerminalTabsViewModel.noteLookedAt(tab)` after selecting the tab: its bell mark goes, its "needs you" clears and
  its notification is withdrawn, as when a tab comes into view. Unit test:
  `TerminalNotificationRouterTests.aJumpClearsTheMarksOfATabThatWasInViewAlready` (fails without the fix).
- **Alternatives considered:** treating a fully covered window as off screen (AppKit's occlusion for these windows is
  not ours to change, and the rule "a partly covered window counts" is the bell's design); clearing marks only in the
  board's action (the menu bar row, ⌃⌥⌘N and notifications go through the same router and had the same gap).
- **Consequences:** A user's explicit jump always ends the tab's attention marks. A bell in a tab that counts as in
  view while its window is covered still shows "Bell rang" rather than "Needs you" (unchanged; noted in the report).
