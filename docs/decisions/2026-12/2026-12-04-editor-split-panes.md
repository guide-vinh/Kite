# The editor area splits into two side-by-side panes over one tab model
- **Date:** 2026-12-04
- **Author:** Supervisor (SPLIT brief: at most two panes side by side; edge drag, ⌘\ and "Split Right" to split; a tab
  strip per pane; draggable divider; the last tab closed un-splits; remembered per project; works with the terminal
  layout mode and editor maximize; the DRAGTABS drag source reused). Details decided and recorded by the SPLIT Lead.

- **Context:** The PO wants to watch two agent terminals at once, or a terminal next to its diff or a file. The
  editor area showed one tab at a time (TERMTAB put terminals into its strip, ADR 2026-12-03
  terminal-tabs-in-the-editor-area; TERMLAYOUT can put all of them there, ADR 2026-12-04 terminal-layout-mode).
- **Decision:**
  - **One tab model, a pane attribute.** `EditorTabsViewModel.tabs` keeps every tab in one order; a pure
    `EditorPaneLayout` (`EditorTabsViewModel.panes`) holds the secondary pane's tab ids, the focused pane, the
    unfocused pane's shown tab and the divider's fraction. `activeTabID` stays "the focused pane's active tab", so Save,
    Find, Get Info, the window title, ⌘W, the acting terminal and every other caller keep their meaning. Activating a
    tab of the other pane moves the keyboard's pane (`EditorPaneLayout.activated`). A pane left without tabs un-splits
    (`normalize`), the remaining pane taking the keyboard when the emptied one had it (`EditorTabsViewModel+Removal`).
  - **Per-pane behaviour:** a new or opened file goes to the focused pane (one preview tab per pane); a file already
    open in the other pane is shown there (no duplicate tab); Show Next / Previous Tab, Close Others and Close Tabs to
    the Right act within the tab's pane; both panes' shown diff tabs count as on screen; a terminal shown in the
    unfocused pane is in view for the bell (`TerminalTabsViewModel.editorAreaOtherPaneTabID`).
  - **Entry points:** ⌘\ (`ShortcutAction.splitEditorTab`, Window > "Split Right", "Move Tab to Other Pane" while
    split) and the tab menus' "Split Right" / "Move to Other Pane" send a tab to the other pane, shown there with the
    keyboard; a lone tab cannot split. A chip or a panel pill dropped on an edge of the editor area
    (`EditorEdgeDropZones`, a quarter of the width each side, only while a tab drag is in flight, under the bands)
    opens that side (left edge: the dragged tab left, every other tab right) or, split, goes to that pane. Each pane's
    band is its own DRAGTABS strip (`TabStripDragState.Strip.editor` / `.secondaryEditor`), so a chip dropped on the
    other band moves there at the slot, with the same `ChipDragSource` and `TabStripDropZone`. ⌃⌘← / ⌃⌘→
    (`focusLeftEditorPane` / `focusRightEditorPane`) give a pane the keyboard; a click into the other pane's editor or
    terminal does too (`paneTookFocus`). The keys are the same in both presets and free in both.
  - **Views:** `EditorPanesView` lays out one column per pane (band, path bar, main area; the banner in the focused
    pane's column) with `EditorPaneDivider` between them: a hairline, a drag strip below the bands (the title-bar row
    keeps moving the window), live while dragged, clamped so each pane keeps `Layout.editorPaneMinWidth` (both halve in
    an area too narrow), stored on release. The primary column keeps its place in the view tree, so splitting never
    rebuilds its editor or re-hosts its terminal. Each pane's `WorkspaceMainView` stacks its own terminals; a terminal
    moved to the other pane is adopted by that pane's container (the session and its process stay). Only the trailing
    band holds the window's buttons (the terminal layout buttons and editor Maximize); Maximize keeps the split.
  - **Persistence:** `EditorTabRecord.isInSecondaryPane` and `TerminalTabRecord.isInSecondaryPane` (written only when
    true, within the existing record versions: an older build ignores them and restores one pane), the divider in
    `AppSettings.editorPaneFractions` (per project, capped like the tab records). Files restore first; when all of them
    were on the right they wait (`pendingSecondaryTabIDs`) for the terminals that filled the left pane.
- **Alternatives considered:**
  - Two `EditorTabsViewModel`s: every extension (restore, file events, renames, diffs, terminals, closing, dirty
    questions) and every caller of "the active tab" would have to pick one or handle both; a move would hand a tab and
    its editor between owners.
  - Duplicating a file tab into the other pane (VS Code): two tabs of one buffer break `tab(for:)`'s one-tab-per-file
    rule, renames and the unsaved questions; a move covers the asked use (terminal beside its diff or file).
  - An AppKit `NSSplitView` for the divider: the panes would be hosted separately and lose the environment (as the
    main and bottom panes are); a SwiftUI drag strip follows `HubDashboardResizeHandle`.
  - Edge zones over the whole area including the bands: they would take drops meant for a strip slot.
- **Consequences:** Diff tabs are not remembered, so a right pane of diffs only comes back unsplit. Vertical stacking
  and more than two panes are not built. The window title and Get Info follow the focused pane. The live checks
  `SP.*` drive ⌘\ in the background and the edge drag with the real pointer.
