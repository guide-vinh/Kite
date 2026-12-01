# Image paths printed in the terminal open on a plain click
- **Date:** 2026-12-01
- **Author:** Supervisor (PO full authority 2026-11-24), brief IMAGECLICK; recorded by the Peer.

- **Context:** PO 2026-12-01: ⌘-click to open an image path is awkward; can a plain click open it? (⌘-click
  to open an image path is awkward; can a plain click open it?). G11 (ADR
  `2026-11/2026-11-25-g11-an-image-path-printed-in-the-terminal-opens.md`, FR-TERM-100) opened an image path on
  ⌘-click or the context menu only. Measured 2026-12-01: Claude Code 2.1.330 turns on mouse reporting in its normal
  UI (DECSET 1000, 1002, 1003, 1006, with 1049), so in an agent tab every plain click goes to the program.
- **Decision:** With Settings → Shell → Behaviour "Open image paths with a single click" on (`AppSettings`
  `terminal.opensImagePathsOnClick`, default on, `TerminalInputBehavior.opensImagePathsOnClick`), a left press with
  click count 1 and no ⌘/⇧/⌥/⌃ on an image path whose file the hover check found (`TerminalImagePathVerifier`; the press
  on the found candidate's cells) opens the viewer on a release over the pressed cell, on both engines
  (`TerminalGridView+ImageClick`, `KiteTerminalView+ImageClick`). While the program reports the mouse the press is
  taken like a ⌘-press on a link: neither press nor release is sent to it; every other click is reported as before.
  Without reporting the press selects as usual and the path opens only when the release leaves nothing selected, so a
  drag selects and opens nothing and a double or triple click still selects (its first click may open the viewer).
  Hovering a found image path without ⌘ underlines it with the pointing hand, no tooltip. Other links and file paths
  keep ⌘-click; ⌘-click on an image path still works; the setting off restores G11's ⌘-click only.
- **Alternatives considered:** Delay the open by the double-click interval so a double-click never opens the viewer:
  rejected, every click would wait about half a second, against the ask. Open on an unverified path (the resolver
  then reports a missing file): rejected, a plain click on a printed name that is not a file would open a "missing"
  viewer and, under mouse reporting, steal a click from the program. Plain click for every link: out of scope, the
  brief keeps ⌘-click for URLs and source paths.
- **Consequences:** A plain click on a path the hover check has not found yet (a click within milliseconds of the
  pointer arriving, or in a window that was not key so no hover ran) acts as before. The viewer covers the trailing
  half of the terminal panel (`Layout.terminalImageViewerWidthFraction`) and takes the keyboard: when the path lies
  under that half, the second click of a double-click lands on the viewer, so the word is not selected; elsewhere the
  second click reaches the terminal, which takes the keyboard back and selects. Spec FR-TERM-100 updated.
