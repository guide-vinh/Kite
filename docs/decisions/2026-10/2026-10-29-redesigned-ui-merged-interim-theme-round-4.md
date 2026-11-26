# Redesigned UI merged (interim theme), round 4 directions pending user choice
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **Merged** `84efd2d`:
  - no title band;
  - every UI and terminal colour comes from asset colorsets mapped by `App/Theme/KiteTheme.swift`, so the round-4
    swap is a colorset edit;
  - the terminal follows the appearance;
  - real file icons;
  - Get Info truncation fixed;
  - a WCAG contrast guard test.
  - Supervisor verification: clean rebuild, 557 tests pass.
- **Ratified (Supervisor):** the additive theme API in CoreKit / TerminalKit (`TerminalTheme`, `TerminalANSIPalette`,
  `TerminalSession.apply(theme:)`). A previous Lead added it without asking; it is additive and tested.
- **OPEN, user decision needed (SLP rule 4, criterion relaxation):**
  - SwiftTerm 1.19.0 draws dim (SGR 2) text as a fixed 50% blend toward the background. On a light terminal background
    the maximum possible ratio is 3.95.
  - Measured: dim default text 3.77 (light) / 4.68 (dark); dim ANSI 1.95–2.68 (light) / 2.13–4.68 (dark).
  - The test currently asserts 3.0 for light dim text, so this is an unapproved exception until the user decides.
  - Round 4's "dim ≥ 5.06" assumed a dedicated dim colour, which SwiftTerm does not support without a dependency patch.
- **Pending live checks:**
  - focused accent selection;
  - unfocused selection grey (only 1.23 / 1.62 vs the sidebar);
  - the prominent button colour;
  - the row-pulse animation (not implemented).
