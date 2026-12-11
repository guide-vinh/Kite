import Foundation

/// How terminals joined the editor area (TERMTAB, `TerminalTabsViewModel.onEditorAreaTabsAdded`).
enum EditorAreaTerminalEntry: Equatable {
    /// Opened there by the user (New Terminal in Editor Area): the last one becomes the active tab, with the keyboard.
    case opened
    /// Restored at launch: they follow the remembered files; terminal `active` (the editor area's active tab when the
    /// project closed) is shown, else the first of them when the strip has no active tab, so the editor area never
    /// shows "No file open" next to a terminal chip (LIVE018). No keyboard is taken. `stripIndexes`: where each
    /// terminal was in the strip, among the files (DRAGTABS); one without an index follows the files. `secondaryPane`:
    /// the terminals that were in the secondary editor pane (SPLIT). `otherPaneShown`: the terminal the pane without the
    /// keyboard showed (PANERESTORE), shown there again.
    case restored(
        active: UUID?, stripIndexes: [UUID: Int] = [:], secondaryPane: Set<UUID> = [], otherPaneShown: UUID? = nil
    )
    /// Reopen Closed Tab (REOPENTAB): back at `place` (its pane while that exists), else after the active tab; it
    /// becomes the active tab, with the keyboard.
    case reopened(EditorStripPlace?)
}
