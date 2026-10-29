/// Every user action that has a keyboard shortcut.
enum ShortcutAction: CaseIterable, Sendable {
    /// File > Open Folder…
    case openFolder
    /// Open a new terminal tab. Used by step 7c; not bound to any menu item in 7a.
    case newTerminalTab
    /// Close the current terminal tab. Used by step 7c; not bound to any menu item in 7a.
    case closeTerminalTab
}
