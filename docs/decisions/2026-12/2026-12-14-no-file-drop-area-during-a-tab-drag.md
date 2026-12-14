# While a tab is dragged, the editor panes have no file drop area
- **Date:** 2026-12-14
- **Author:** Lead NEXT0118 (brief DROPOPEN4, PO full authority 2026-11-24); recorded by Peer DROPOPEN4

- **Context:** FR-PRJ-15 puts an AppKit drop area (`FileOpenDropView`) in front of each editor pane, strip included,
  because the strip's SwiftUI `onDrop` and the editor's text view took files before an area behind them
  (ADR 2026-12-09-files-dropped-on-the-editor-open). Hosted run 48765560149 (DROPOPEN3, step `drag AXButton:c.txt ->
  AXButton:e.txt` of dropopen/h3-modes): with the area in front, a tab dragged onto the other pane's strip did not move
  (`editor strip 2 holds 4 tabs (strips: [3, 3])`). Tab drags carry only Kite's tab-drag type, no file.
- **Decision:** `EditorPaneFileDrop` takes `takesFiles`; `EditorPanesView` passes `!viewModel.tabDrag.isDragging`, so
  the area is out of the view tree from the start of a tab drag (`TabStripDragState.begin`, called by `ChipDragSource`
  before the drag session starts) until the mouse button is up. The hover state is cleared with it. A tab drag stays
  within its window (DRAGTABS), so no other window needs to know.
- **Alternatives considered:** The area behind the strip again: the strip then refused files (hosted run 48138146656).
  The strip's `onDrop` taking file URLs as well: SwiftUI's drop reports no end of the drag, and opening must wait for it
  (`WorkAfterDrag`). Forwarding tab drags from the area to the strip: the strip's drop delegate is SwiftUI's, not
  reachable from AppKit.
- **Consequences:** Files cannot be dropped on an editor pane while a tab drag is in flight, which one pointer cannot do
  anyway. Text dragged inside the editor already passed the area (hosted run 48737895031, dropopen/h1-split).
