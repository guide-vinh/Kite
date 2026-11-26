# Kite engine selection over redraws and mouse tracking (KE-A + fix round 1; Lead decisions)
- **Date:** 2026-11-19
- **Author:** KE-A + fix round 1; Lead decisions

- **The Kite engine keeps a selection by the SEL1 rule**: kept while its selected text is unchanged, compared with
  text read in the same lock hold as the frame it judges (never a screen the feed thread has moved on from). A
  screen copied while synchronized output (2026) is set is half drawn, so it is never compared: the next frame
  without 2026 does the check. Other text clears the selection only when it still differs at least
  `TerminalKitTiming.selectionOutputCheckDelay` later (next frame or a one-shot timer), so a frame split over two
  reads is judged whole; a resize, a main ↔ alternate switch or the first line leaving the buffer clears at once.
  Reason: parity with SEL1 on the SwiftTerm engine; Claude Code redraws its live region on every spinner tick.
- **Option bypasses mouse tracking on the Kite engine as Shift does; under tracking an Option-drag selects linear
  text**, without tracking it stays rectangular (T11). Reason: same bypass as the SwiftTerm engine (SEL1) and
  iTerm2; Option cannot mean both "bypass" and "rectangle" under tracking.
- **A release that finds changed text puts off copy on select**: the copy runs when a later check keeps the
  selection, and nothing is copied when it is cleared. Reason: copying at once could copy a half-drawn frame;
  dropping the copy would lose a selection that survives the split frame.
