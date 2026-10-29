/// Every user action that has a keyboard shortcut.
enum ShortcutAction: CaseIterable, Sendable {
    /// File > Open Folder…
    case openFolder
    /// File > New Terminal Tab (`TerminalCommands`).
    case newTerminalTab
    /// The single ⌘W item: closes the current terminal tab while the terminal has keyboard focus, otherwise the
    /// window (see `CloseCommandRouter` and `TerminalCommands`).
    case closeTerminalTab
}
