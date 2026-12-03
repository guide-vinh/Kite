# Terminal tabs drag within and between the panel strip and the editor strip, by ⌃⌘T's path
- **Date:** 2026-12-03
- **Author:** Supervisor (DRAGTABS brief, after TERMTAB); recorded by the DRAGTABS Peer

- **Context:** TERMTAB (ADR 2026-12-03-terminal-tabs-in-the-editor-area) moved terminals between the panel and the
  editor strip by menu and ⌃⌘T only ("Drag between strips is not built"). The PO wants to drag a terminal tab to
  reorder it in either strip and to move it between them, dropping at the pointed place, with the session intact and
  the order kept for the restore.
- **Decision:**
  - SwiftUI system drags: a chip is a drag source (`TabStripChipDrag`, `.onDrag`), a strip a drop target
    (`TabStripDropZone` + `TabStripDropDelegate`); the drag carries `TabStripDragItem` under Kite's own exported type
    (`KITETabDragType` = `$(PRODUCT_BUNDLE_IDENTIFIER).tab-drag` in Info.plist, conforming to `public.data`,
    `.ownProcess`) — not text, so a terminal or editor under the pointer never types it, and a strip shows its line
    only for a Kite tab drag. Esc and a drop outside are AppKit's own cancel.
  - One `TabStripDragState` per window (`WorkspaceViewModel.tabDrag`): the dragged tab, the insertion line's target
    and the chips' frames per strip. `.onDrag` has no end callback, so from `begin` the state polls the mouse button
    (`NSEvent.pressedMouseButtons`, `Timing.tabDragEndPoll`) and ends the drag (state and line cleared) once it is up;
    a drop captures the dragged tab synchronously in `performDrop` and acts only when its payload names it. A file or
    diff tab may drop only in the editor strip.
  - `WorkspaceViewModel+TabDrag.drop`: panel→editor is `moveTerminalToEditorArea(_:atSlot:)`, editor→panel is
    `moveTerminalToPanel(_:atSlot:)` (the ⌃⌘T path with a slot), same-strip drops reorder
    (`TerminalTabsViewModel.movePanelTab`, `EditorTabsViewModel.moveTab`). Pure geometry in `TabStripDropTarget`.
  - Order: `tabs` keeps each strip's terminals in its own places (`TabStripDropTarget.filling`); the editor strip's
    terminal order is copied into `tabs` after every editor-strip change (`setEditorAreaOrder`).
    `TerminalTabRecord.editorStripIndex` (optional, editor-area tabs only, within record version 4) remembers a
    terminal's place among the files; the restore inserts terminals at those places in rising order.
  - Insertion line: a 2 pt accent bar, chip height, in the gap (`TabStripInsertionLine`); it slides 80 ms and chips
    slide 180 ms after a drop, both without animation under Reduce Motion (`Motion+TabDrag`).
- **Alternatives considered:** A `DragGesture` with an in-window ghost (own Esc handling and preview, no cross-pane
  drop between the separately hosted main and bottom panes); text payload like the rail (a drop on a terminal types
  it); `public.data` as the type (any file dragged in after a cancelled tab drag showed the line); an `NSEvent`
  monitor for mouse-up (not known to see the up inside AppKit's drag session; the button state always tells).
- **Consequences:** Dropping on a terminal's body (not its strip) does nothing. An older build ignores
  `editorStripIndex` and puts the terminals after the files. The live check `DT.move` drags with the real pointer (an
  AppKit drag session follows the HID pointer, so a PID-posted drag cannot start one): `InputGate.pointerDrag`, only
  while the Mac has been idle 20 s and the copy's windows are under both ends (`PointerDragPolicy`), stopping when the
  cursor moves on its own, the cursor put back afterwards; otherwise NOT RUN.
