# Hide Terminal shows a chevron down, not an arrow down to a line
- **Date:** 2026-12-15
- **Author:** Supervisor (PO defect report 2026-12-15); recorded by the hideicon Peer

- **Context:** The Hide Terminal button in the terminal panel's header (`TerminalHideButton`) drew the SF Symbol
  `arrow.down.to.line` (ADR 2026-12-08, terminal-panel-buttons). The PO read it as Download.
- **Decision:** `SymbolName.hideTerminal` (App/Constants/SymbolName.swift) is `chevron.down`: collapse the panel down.
  Behaviour, tooltip and labels are unchanged.
- **Alternatives considered:** A minus: beside "+" it reads as Remove Tab (ADR 2026-12-08). A panel rectangle: the
  header already has the rectangle-shaped Terminals as Tabs button next to it, so two such glyphs would blur together.
  Keeping `arrow.down.to.line`: it reads as Download.
- **Consequences:** `TerminalPanelButtonsTests.theGlyphsExist` checks the new symbol by its constant. Live-check steps
  find the button by its label, not its glyph, so they need no change.
