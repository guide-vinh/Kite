# In the Files tree a press selects the row (Finder's rule), and the click it ends as opens it
- **Date:** 2026-12-24
- **Author:** Hub, 2026-12-19 (the drag follows Finder), PO approved 2026-12-24; recorded by the Peer B3A0120, who chose
  that the press itself opens nothing

- **Context:** Brief B3A0120: "a press on an unselected row selects it, then the drag starts, and the dragged file is
  the pressed row's file". Since the table takes the press (ADR 2026-12-19-the-tree-s-table-drags-the-pressed-row) it
  drags the pressed row, but AppKit does not select a row it drags from: the old row stayed selected (hosted run
  50473986852, `treemove/h1-rightfile` and `h3-straight`). In Kite selecting a row also opens its file.
- **Decision:** `TreeRowPressMonitor` selects the row in the tree's model (`FileTreeSelectionViewModel.rowPressed`)
  before it hands the press to the table, when the press has neither ⌘ nor ⇧ and the row is not selected
  (`TreeRowPress.selectsRow`). The press opens nothing. When it ends as a click, `rowClicked` opens the row once,
  unless the list has reported the click itself. A press on a selected row changes nothing, so a drag from one of
  several selected rows keeps them; ⌘- and ⇧-clicks stay the table's.
- **Alternatives considered:** (a) select and open at the press: in the Tabs layout the file's tab would cover the
  terminal or Chat tab the row is being dragged to, and a maximized terminal would restore the layout mid-drag. (b)
  select in the table (`selectRowIndexes`): the drag then depends on the table's selection and on SwiftUI's reaction to
  it in the middle of the press; with the model alone the table drags the pressed row whether or not the list has
  caught up. (c) select when the drag starts: not what a press does in Finder, and round 1 of B3a did that and dragged
  the wrong file.
- **Consequences:** After a drag the row is selected while the editor still shows the file from before; a click on the
  row opens it. The same holds for a row its menu selected, or the last of several rows to stay.
  A drag that starts with the click that activates the window goes through the rows' own gestures and does not
  select. Proof: `AppTests/TreeRowPressTests.swift`, `AppTests/FileTreePressSelectionTests.swift`; hosted steps
  `treemove/h1-rightfile`, `h3-straight`, `h4-finder` (its F01 fails without the press's selection), `h5-modes`,
  `h6-unopened`.
