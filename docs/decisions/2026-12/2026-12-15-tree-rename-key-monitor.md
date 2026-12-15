# The Files tree takes its Rename key with a local key monitor, before the window
- **Date:** 2026-12-15
- **Author:** Lead NEXT0119 (item B2 TREEQL), PO full authority 2026-11-24; recorded by the Peer

- **Context:** Return on a selected Files-tree row (Kite classic Rename, `ShortcutAction.renameItem`) opened no rename
  sheet with real keys: hosted row TREEQL Q00 failed on the release base 54d1e4eb (run 49527660411) and on the TREEQL
  tip (run 49524721539). The row stayed selected, the tree kept the keyboard (focus: AXOutline "Sidebar"), no sheet.
  Space, handled by the same `onKeyPress(keys:)` on the list, worked in the same run (Q01). So Return never reached
  the list's `onKeyPress`: something in the window's own handling of the key (the outline's table view or a key
  equivalent) takes it first. The unit tests only checked the key-to-action mapping (`FileTreeKeyAction`), never the
  delivery, so the old defect shipped.
- **Decision:** `FileTreeRenameKeyCatcher` (a background `NSViewRepresentable` of the tree list) installs an app-level
  local key-down monitor while it is in a window. A key-down that is the keymap's Rename key (`FileTreeRenameKey`), in
  the tree's window, with the tree focused and no sheet attached, starts the rename and is dropped. Anything else goes
  on untouched. `FileTreeKeyAction` keeps `.rename` for the `onKeyPress` path.
- **Alternatives considered:** `ShortcutKeyCatcher` (`performKeyEquivalent`), the Changes list's pattern: rejected
  because it is not known which step takes Return; if it is another key equivalent earlier in the view order, the
  catcher would still lose it. A local monitor sees the key before the key-equivalent pass and before the table view.
  `contextMenu(forSelectionType:primaryAction:)`: its action also fires on a double click, which opens a permanent
  tab here.
- **Consequences:** Hosted rows Q00 (q1-keys) and K01 (treekeys/k1-basics) guard Return-rename. The Changes list's
  Return (Open, `onKeyPress`) may have the same delivery gap; it is not covered by this change.
