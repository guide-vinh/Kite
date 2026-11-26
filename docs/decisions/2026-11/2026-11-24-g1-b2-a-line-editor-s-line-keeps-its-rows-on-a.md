# G1-B2: a line editor's line keeps its rows on a width change; only EL 2 ends a soft wrap (Peer G1-B2, PO full authority 2026-11-24)
- **Date:** 2026-11-24
- **Author:** Peer G1-B2, PO full authority 2026-11-24

- *Context:* After the TEMB demo's font change (86 to 59 columns) the Kite engine showed one prompt line twice. zsh
  (captured in a PTY) redraws on SIGWINCH by moving up the rows it counted between the prompt's start and the cursor
  at the old width, then `CR`, `CSI J` and the prompt. The Kite reflow (T13, ADR 0031 D4) wrapped the prompt's line
  again and moved the cursor with its text, so the redraw started one row too low (a copy above it) when narrowing and
  one row too high (the line above erased) when widening. Separately, `CR EL 0` from column 0, which zsh sends after
  the terminal wraps a typed line, ended that line's soft wrap (T13 fix round 3), so a typed command split in two.
- *Decision:* While bracketed paste is on and the normal screen is shown (a line editor waits at the cursor), reflow
  keeps the grid rows of the cursor's logical line row for row, cropped or padded, the cursor on its row with its
  column clamped, as SwiftTerm and xterm.js always do. Every other line, and the cursor's line without a line editor,
  wraps again as before. Of the line erases only EL 2 ends the continuation of the row above; EL 0 from column 0 and
  EL 1 through the last column keep it, as in xterm and SwiftTerm (ED keeps the round-3 rule, so `clear` still
  separates history from the prompt).
- *Alternatives considered:* Always keeping the cursor's line (SwiftTerm's rule): breaks T13's exact round trip for a
  program that printed a partial line and is not redrawing, and 27 tests that pin it. Wrapping the line but keeping
  the cursor's row offset: leaves stale continuation rows under a `CR` redraw (progress bars). Using OSC 133 marks
  only: plain shells without Kite's integration would keep the bug.
- *Consequences:* While editing, a narrowed prompt line is cropped until the shell redraws it (it always does on
  SIGWINCH). `ZshResizeParityTests` pins TerminalCore to SwiftTerm on captured zsh resizes, exactly.
