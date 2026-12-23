# The Files tree's table is the one owner of a row drag, and it gets the press at once, so it drags the pressed row
- **Date:** 2026-12-19
- **Author:** Lead NEXT0120 (brief B3a, design preference: one drag owner = the table, Finder's rule); recorded by the
  Peer TREEMOVE-A, updated by the Peer of round 2 (BRIEF-A2-0120)

- **Context:** A row dragged straight up or down inside the tree left a highlight, and a right click or the next row
  drag right after it did nothing (`dropopen/h5-tree`, red on main in every run, e.g. 50448605894). DEFECTS0116 found
  two drag owners: `.onDrag` made the row's cell start the drag while the list's table tracked the same press for its
  drag selection and then waited for a mouse-up the drag session had taken. Its fix, `.itemProvider` (commit 0bbd4b43),
  was reverted (ef20878a): a row dropped on Chat delivered another row's file in 2 of 2 hosted runs.
- **Decision:** `FileTreeView` gives each row to the list with `.itemProvider` (`FileTreeDragItem`), so the table
  starts every row drag. A left press on a row in the key window of the active app goes straight to the table:
  `TreeRowPressMonitor` (a local monitor owned by `TreeDropView`) calls the table's `mouseDown` with the original
  press and keeps the event from the window, so the rows' SwiftUI gestures never see it (`TreeRowPress.rowForTable`,
  pure). The table then selects, takes ⌘- and ⇧-clicks (TREEMULTI) and drags the PRESSED row with its own picture;
  dragging a row that is not selected drags that row, dragging a selected row keeps the selection. (Corrected
  2026-12-24: AppKit does not select the row it drags from; the press selects it, ADR
  2026-12-24-a-press-selects-the-row-a-click-opens-it.) When the press ends as a click on its row, the monitor tells the tree
  (`TreeRowPressTree.clicked`): the tree takes the keyboard (FIXBASICS7) and a second click opens the row (permanent
  tab, folder open or close), so Return stays Rename. Left to the window as before: a press on a folder's disclosure
  button (`TreeRowPress.disclosureSpan`, the row's layout with `Layout.treeDisclosureHitSlop`), ⌃-clicks (the menu),
  presses off the rows or while the rows are being updated, and the click that activates the window or the app
  (UX1-12: the rows' first-click chrome and taps stay for it). `TreeDropView.offerRowsAsCopies` sets the table's local
  operation mask to copy (a terminal and the editor area ask for a copy).
- **Round 1 (replaced):** the rows' gestures stayed and a monitor selected the pressed row at the press's first drag
  event. The wrong file stayed (hosted 50468058413, IW.chatdrop: Chat got README.md, the row below the pressed
  iw-drop.png): the gestures held the press back from the table until the pointer moved, and the table dragged the row
  under the pointer by then. Rows that move sideways first stayed on the pressed row and never saw it.
- **Alternatives considered:** (a) keep `.onDrag`: the two-owner defect stays. (b) `.itemProvider` alone (0bbd4b43):
  the wrong file on Chat. (c) the provider returns the pressed row's URL whatever row the table asks for: the drag
  image would show the other row, and a multi-row drag (B4b) could not work. (d) round 1's selection at the first
  drag event: the table still got the press late. (e) the row starts its own AppKit drag session from a monitor, as
  editor tab chips do: two owners again. (f) remove the rows' gestures and `takesFirstClick`: the activating click
  (UX1-12) and its hosted tests rely on them, and a SwiftUI row may still hold the press; the monitor does not depend
  on what SwiftUI does with it.
- **Consequences:** A drag of a row that is not selected moves the selection to it; the editor keeps its file (ADR
  2026-12-24-a-press-selects-the-row-a-click-opens-it; FR-TREE-24, FR-TERM-45). A drag that starts with the click activating the window still
  goes the old way (rare: the window was in the back). A press within 4 pt of a disclosure button is the button's.
  Proof: `AppTests/TreeRowPressTests.swift`; hosted steps `dropopen/h5-tree`, `treemove/h1-rightfile`,
  `treemove/h2-chat`, `treemove/h3-straight` (straight drags down to a terminal, Chat's composer and another app, from
  a focused and a not focused tree, the row not selected and selected; the row below must not arrive), with a control
  run on round 1's app code. B3b (moves inside the tree) and B4b (multi-row drags) build on the same owner.
