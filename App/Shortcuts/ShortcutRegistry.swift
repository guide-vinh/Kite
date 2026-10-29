/// The one place where keyboard shortcuts are defined. Views and commands read shortcuts only from here.
enum ShortcutRegistry {
    static func shortcut(for action: ShortcutAction) -> Shortcut {
        switch action {
        case .openFolder:
            Shortcut(key: "o", modifiers: [.command])
        case .newTerminalTab:
            // ⌘T: free in Kite (single `Window` scene, no automatic window tabbing). See `TerminalCommands`.
            Shortcut(key: "t", modifiers: [.command])
        case .closeTerminalTab:
            // ⌘W: also the system Close shortcut. The system item is replaced by one routed item, so only one ⌘W
            // menu item exists (see `TerminalCommands`, `CloseCommandRouter`).
            Shortcut(key: "w", modifiers: [.command])
        }
    }
}
