# The tree takes Finder's ⌘C, ⌘V, ⌘D and Undo Rename; relaunch keeps the key window in front
- **Date:** 2026-12-10
- **Author:** Peer BASICS3B (PO full authority 2026-11-24, delegated by the Supervisor); recorded by the Peer

- **Context:** BASICS3 brief (basics2 rows f04-tree2 F16-F18 and w04-windows W23 failed on main and on 0.1.15). In the
  tree ⌘C, ⌘V, ⌘D and ⌘Z after a rename did nothing (basics2/LIST.md "missing"). After ⌘Q and a relaunch the window
  created last came up in front, not the one that was key at quit.
- **Decision:** (1) `FileTreeView` hooks Edit > Copy and Paste (`onCopyCommand`, `onPasteCommand(of: [.fileURL])`);
  the files go through `PasteboardWriting.write(fileURLs:)` / `fileURLs()`, so the live-check copy's named clipboard is
  used as for Copy Path. Paste and ⌘D (`ShortcutRegistry.duplicateTreeItem`, fixed in both presets, a tree key like →
  and ←) reuse the drop's copy (`FileTreeDropViewModel.drop(_:into:copyWord:)`) with the new
  `FileImportPolicy.duplicate(word:)` for an item in its own folder (Finder's "copy" names, `DuplicateName`).
  (2) A tree rename registers its inverse with the window's undo manager (`FileTreeActionsViewModel.undoManager`, set
  by the view); Undo registers the Redo. (3) `ProjectWindowsModel.prepareForTermination()` stores the window records
  back to front (`keyOrder`), so the launch restore, which opens them in order, ends on the window that was key last.
- **Alternatives considered:** Duplicate as a File menu item with ⌘D: rejected, Duplicate Line has ⌘D and one key is
  never given to two menu items (ADR 0030). A context-menu Duplicate / Paste item: left for later, it changes the menu
  shape that FileContextMenu tests pin. Undo of Move to Trash (Finder's Put Back): not done, Kite does not know the item's
  place in the Trash for every volume. A stored z-order field in `ProjectWindowRecord`: not needed, the order of the
  stored array already is the open order.
- **Consequences:** The tree's undo uses the window's undo manager, the editor keeps its buffer's own (no mixing). ⌘V
  with a Finder Copy copies into the project; a taken name asks as a drop does.
