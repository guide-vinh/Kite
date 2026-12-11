# The terminal the pane without the keyboard showed comes back there, and a closing workspace keeps its split
- **Date:** 2026-12-11
- **Author:** Peer PANERESTORE2 (PO full authority 2026-11-24, Supervisor brief panerestore); recorded by Peer PANERESTORE2

- **Context:** Follow-up of 2026-12-11-keyboard-pane-after-relaunch. Live run 48727974869 p2 (Tabs layout, two
  terminals left, pic2.png right with the keyboard): after the relaunch the left pane showed the strip's first terminal,
  not the second one it showed at quit. Gate 48728059220: `theRightPanesFileKeepsTheKeyboardOverTheTerminalsInTabsLayout`
  came back unsplit, because `WorkspaceViewModel.close()` ended every terminal (`terminateAll`), whose `onTabClosed`
  removed each from the editor strip; the pane left empty un-split the area and the editor wrote that record. The same
  loses the split on Close Project and reopening the project.
- **Decision:** (1) `TerminalTabRecord.isEditorAreaOtherPaneShown` (optional, within version 4) remembers the terminal
  the unfocused pane shows (`TerminalTabsViewModel.editorAreaOtherPaneTabID`, written when it changes); the restore
  passes it in `EditorAreaTerminalEntry.restored(otherPaneShown:)` and `EditorTabsViewModel.restorePanes(ofTerminals:
  secondary:otherPaneShown:)` shows it in that pane again. (2) `WorkspaceViewModel+TerminalTabs` does not remove a
  terminal from the editor strip while the terminal panel is closed (`isClosed`, the workspace going away).
- **Alternatives considered:** Remembering the other pane's tab by strip index in `EditorTabsRecord.otherActiveIndex`:
  that record holds files and diffs only, so a terminal index would mean another tab in an older build. Stopping the
  editor's writes after close instead of the removal: a new flag on the editor view model for the same effect.
- **Consequences:** An older build ignores the new key. Split layout (terminals in the panel): at a relaunch the shown
  panel terminal still takes the keyboard (05-ui-states, terminal Running row), over the editor pane that had it at
  quit; live step p3 now checks that, and whether the editor should keep the keyboard is a PO decision.
