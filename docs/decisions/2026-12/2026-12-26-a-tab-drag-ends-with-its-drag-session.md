# A tab drag ends with its drag session, not with the mouse button
- **Date:** 2026-12-26
- **Author:** Supervisor (PO: "fix xong hết rồi release")

- **Context:** the live row DT.pointer lost a drop in 3 of 37 hosted runs, at different steps, also on older code: the
  tab stayed where it was. `TabStripDragState` read the mouse button every 100 ms and forgot the dragged tab as soon as
  it was up. The drop reaches the strip a moment later; when a reading fell in between, `performDrop` found no dragged
  tab and refused.
- **Decision:** the end of the chip's AppKit drag session ends the drag state (`ChipDragSource`,
  `TabStripDragState.end(ofPress:)`); it comes after the drop. The button watch stays as a fallback and waits
  `Timing.tabDragDropGrace` (1 s) after the button is up.
- **Alternatives considered:** only a longer poll interval (the same race, rarer); remembering the dragged tab in the drop
  delegate when it enters the strip (a second copy of the state in each strip).
- **Consequences:** after a drag let go outside, the state lives until the picture has slid back. One press still begins
  one drag, and an old session's end leaves a newer drag alone.
