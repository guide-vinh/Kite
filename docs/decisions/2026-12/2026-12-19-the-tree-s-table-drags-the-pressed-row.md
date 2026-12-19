# The Files tree's table is the one owner of a row drag, and a drag on a row that is not selected selects it first
- **Date:** 2026-12-19
- **Author:** Lead NEXT0120 (brief B3a, design preference: one drag owner = the table, Finder's rule); recorded by the
  Peer TREEMOVE-A

- **Context:** A row dragged straight up or down inside the tree left a highlight, and a right click or the next row
  drag right after it did nothing (`dropopen/h5-tree`, red on main in every run, e.g. 50448605894). DEFECTS0116 found
  two drag owners: `.onDrag` made the row's cell start the drag while the list's table tracked the same press for its
  drag selection and then waited for a mouse-up the drag session had taken. Its fix, `.itemProvider` (commit 0bbd4b43),
  was reverted (ef20878a): a row dropped on Chat delivered another row's file in 2 of 2 hosted runs.
- **Decision:** `FileTreeView` gives each row to the list with `.itemProvider` (`FileTreeDragItem`), so the table
  starts every row drag. The table drags its selected rows, and the rows' own gestures (`takesFirstClick`, the two
  taps, FIXBASICS7) keep a press from selecting before the drag. So `TreeRowPressMonitor` (owned by `TreeDropView`, a
  local monitor that passes every event on) selects the pressed row at the press's first drag event when it is not
  selected and no ⌘, ⇧ or ⌃ is held (`TreeRowPress`, pure). Finder's rule: dragging a row that is not selected drags
  it and selects it; dragging a selected row drags the selection. `TreeDropView.offerRowsAsCopies` sets the table's
  local operation mask to copy (a terminal and the editor area ask for a copy). A plain click still selects as before.
- **Alternatives considered:** (a) keep `.onDrag`: the two-owner defect stays. (b) `.itemProvider` alone (0bbd4b43):
  the wrong file on Chat. (c) the provider returns the pressed row's URL whatever row the table asks for: the drag
  image would show the other row, and a multi-row drag (B4b) could not work. (d) select at the mouse-down: a click on
  a folder's disclosure button would select the folder. (e) the row starts its own AppKit drag session from a monitor,
  as editor tab chips do: two owners again, since the table still tracks the press.
- **Consequences:** A drag of a row that is not selected moves the selection to it, so the editor shows it in the
  preview tab, as a click does (FR-TREE-24, FR-TERM-45 updated). Proof: `AppTests/TreeRowPressTests.swift`; hosted
  steps `dropopen/h5-tree`, `treemove/h1-rightfile`, `treemove/h2-chat` (rows onto a terminal, the editor, another
  app and Chat's composer, each with the dragged row not selected and selected), with a control run on the code
  without `TreeRowPressMonitor`. B3b (moves inside the tree) and B4b (multi-row drags) build on the same owner.
