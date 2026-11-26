# G3: the sessions board is an overlay card, not a fourth sidebar segment (G3 Lead; Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-25
- **Author:** G3 Lead; Supervisor, PO full authority 2026-11-24

- *Context:* ADE roadmap G3 asks for one in-window board of every agent tab across the open projects. Each row shows the
  agent, its state and wait reason, context, project and branch, and last activity. Click or ↩ jumps to the tab, and a
  Review action opens G2's session changes. The brief preferred a form that stays visible while the user works in a
  terminal. The Supervisor added a condition: a fourth sidebar segment changes the three-chip navigator the PO approved
  at step 47, so it may be chosen only if it fits at Extra Large text in the narrowest sidebar with no truncation.
- *Decision:* The board is an **overlay card** over the project window, like Quick Open and Command History. A key and
  a menu item open it. ↑/↓ select, ↩ jumps to the tab focused, a key reviews the row, and Esc closes it and gives the
  keyboard back. Its rows are the shared `MenuBarSessionRow`s from `MenuBarSessionsSnapshot`. The global "Next Session
  That Needs You" key (oldest waiting first) works without opening the board.
- *Evidence:* G3-B phase 1 rendered both forms with `kiteSky-medium-light` and `kiteSky-extraLarge-dark`. The fit test
  (`SessionsBoardFitTests`) ran at Extra Large in the 286 pt sidebar:
  - The four labelled chips need 485 pt (EN) or 460 pt (VI), so the navigator falls back to its compact row and three
    chip labels disappear.
  - All 7 session names were cut, for example "Port the parser" needs 117 pt and gets 66 pt.
  - 5 of the 7 context lines were cut, and the long branch got 136 of the 484 pt it needs.
  - The step-47 `SidebarNavigatorFitTests` failed at every text size.

  The overlay showed every name, state, reason and context in full at both sizes.
- *Alternatives considered:*
  - A fourth sidebar segment. It stays visible beside the terminal, but it is rejected: it fails the fit condition by
    a wide margin and breaks the approved navigator.
  - A wider minimum sidebar. Rejected: it takes width from the terminal, which is the ADE's main surface.
  - A tab in the bottom panel. Rejected: the bottom panel is the terminal, so the board would hide the terminal it is
    meant to sit beside, and it has no room for a second tool window in the layout.
  - A separate floating window. Rejected: it is a new window type with its own focus and Spaces rules, for the same
    content.
- *Consequences:*
  - The board does not stay on screen while the user types. Two things that already exist give the always-visible
    signal: the menu bar icon (attention state, FR-TERM-83) and the terminal pills. The global next-needs-you key gives
    the one-keystroke path.
  - The card takes the keyboard only when the user opens it. Updates never move focus.
  - The navigator stays at three chips, so step 47's design and fit tests are unchanged.
  - The card's list scrolls, and its height is limited by the window.
