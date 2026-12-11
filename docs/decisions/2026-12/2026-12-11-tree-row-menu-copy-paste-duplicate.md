# The tree's row menu offers Copy, Paste and Duplicate, between the open items and Copy Path
- **Date:** 2026-12-11
- **Author:** Lead (PO full authority 2026-11-24); recorded by Peer TREEMENU

- **Context:** FR-TREE-27 gave the tree Finder's ⌘C, ⌘V and ⌘D, but the row menu (FR-TREE-13) had no items for them,
  so a Mac user could not find them. The spec's menu order did not place them.
- **Decision:** `FileContextAction` gains `copy`, `paste`, `duplicate`, one section after Reveal / Open / Terminal and
  before Copy Path (VS Code's place for Copy and Paste), with ⌘C, ⌘V, ⌘D shown (`ShortcutRegistry.copyTreeItem`,
  `pasteTreeItem`, `duplicateTreeItem`). They call the keys' functions (`FileTreeActionsViewModel.copy(_:)`,
  `paste(into:)`, `duplicate(_:)`) on the clicked row, as every other row menu item does. Copy and Duplicate are
  disabled on the empty area (the root), Paste is enabled only while the clipboard holds files. A row's accessibility
  actions do not read the clipboard per row, so they offer no Paste. Changes rows get none of the three.
- **Alternatives considered:** acting on the selection instead of the clicked row (rejected: a right-click on an
  unselected row would copy another item); Finder's order (Duplicate beside Rename, Copy alone, Paste lower; rejected:
  three scattered sections in a short menu).
- **Consequences:** FR-TREE-13, FR-TREE-14, FR-TREE-27 and 05-ui-states updated; live step basics2 f05 covers the
  items with the real pointer.
