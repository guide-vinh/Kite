# Terminal selection while a program redraws (SEL1, SwiftTerm engine; Peer design choices)
- **Date:** 2026-11-19
- **Author:** SEL1, SwiftTerm engine; Peer design choices

- **Fixed in the SwiftTerm engine**, the default (`AppSettings.terminalEngine` = `.swiftTerm`); the Kite engine is
  not changed (its gaps are in `docs/slp/reports/SEL1.md`). SwiftTerm stays pinned and unpatched.
- **A selection survives output; it is cleared only when its own text changes** (iTerm2's rule). SwiftTerm v1.19.0
  cleared it before every chunk of output and on every line feed while mouse reporting was allowed, so each Claude
  Code spinner tick dropped it. Kite parses output with reporting not allowed and checks the selection 30 ms later
  (`TerminalKitTiming.selectionOutputCheckDelay`, so a frame split over two reads is judged whole; deferred while
  synchronized output is on): kept while its text is unchanged; moved up with its lines when a full scrollback drops
  lines; cleared when its text changed, its first line left the buffer, or the screen switched.
- **With mouse tracking on, a plain drag goes to the program; Option-drag and Shift-drag select in Kite.** Reason:
  that is iTerm2's behaviour (Option bypasses mouse reporting; Terminal.app's modifier was not checked here), and
  Claude Code's fullscreen renderer (the one that turns tracking
  on: 1000 + 1002 + 1003 + 1006, read from the local 2.1.311 binary's strings) has its own selection with copy on
  select through `pbcopy`, which a Kite-side drag would break. Shift was already SwiftTerm's bypass (unless the
  program asked for Shift, XTSHIFTESCAPE); Option is new.
- **A drag starts at the press's cell**, not at the first drag event (SwiftTerm's anchor), so a fast drag does not
  lose its first characters.
