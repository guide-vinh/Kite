# ⌘↓ in the focused Files tree opens the selected row, as in Finder
- **Date:** 2026-12-15
- **Author:** Supervisor (product decision, PO full authority 2026-11-24), via the NEXT0119 Lead; recorded by Peer 4 (B2 TREEQL).

- **Context:** TREEKEYS k1 row K04 (Finder's open key on a tree row) failed on the base and on TREEQL: ⌘↓ is View >
  Next Prompt in both presets (`ShortcutRegistry.jumpToNextPrompt`), and the tree had no ⌘↓. ⌘O is Open Folder… in
  Kite (a modal open panel), so Finder's ⌘O cannot be the tree's open key.
- **Decision:** while the Files tree list has keyboard focus, ⌘↓ opens the selected row: a closed folder opens (an open
  one stays open), a file opens in a permanent editor tab, as a double click does. One fixed entry,
  `ShortcutRegistry.openTreeItem` (`ShortcutRegistry+Outline.swift`), handled by the tree's `onKeyPress`
  (`FileTreeKeyAction.open`, `FileTreeView.openSelection()`, `FileTreeViewModel.openRow(at:)`), so it is scoped to the
  tree's focus (`ShortcutContext.fileTree`). Next Prompt keeps ⌘↓ when a terminal has focus: its menu item is
  enabled only then (`ShortcutContext.terminal`, `TerminalBlockCommands`), so with the tree focused the disabled item
  does not take the key and it reaches the tree. ⌘O is unchanged.
- **Alternatives considered:** ⌘O as in Finder: rejected, it is Open Folder… app-wide. A keymap action the user can
  rebind: rejected for now, like the other outline keys (→ ← ⌘D Space) it is fixed in every preset. Leaving ⌘↓ unbound
  in the tree: rejected, Finder users press it there.
- **Consequences:** `FileTreeKeyAction.keys(in:)` now also listens for ↓ (plain ↓ is not an action and is left to the
  list, which moves the selection). Tests: `FileTreeOpenKeyTests`, `KeymapSettingsViewModelTests`. Live: k1 row K04.
