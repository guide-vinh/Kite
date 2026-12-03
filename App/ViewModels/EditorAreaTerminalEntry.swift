import Foundation

/// How terminals joined the editor area (TERMTAB, `TerminalTabsViewModel.onEditorAreaTabsAdded`).
enum EditorAreaTerminalEntry: Equatable {
    /// Opened there by the user (New Terminal in Editor Area): the last one becomes the active tab, with the keyboard.
    case opened
    /// Restored at launch: they follow the remembered files; terminal `active` (the editor area's active tab when the
    /// project closed) is shown, else the first of them when the strip has no active tab, so the editor area never
    /// shows "No file open" next to a terminal chip (LIVE018). No keyboard is taken.
    case restored(active: UUID?)
}
