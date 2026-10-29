/// The one place where keyboard shortcuts are defined. Views and commands read shortcuts only from here.
enum ShortcutRegistry {
    static func shortcut(for action: ShortcutAction) -> Shortcut {
        switch action {
        case .openFolder:
            Shortcut(key: "o", modifiers: [.command])
        case .newTerminalTab:
            // Used by step 7c; not bound to any menu item in 7a.
            Shortcut(key: "t", modifiers: [.command])
        case .closeTerminalTab:
            // Used by step 7c; not bound to any menu item in 7a.
            Shortcut(key: "w", modifiers: [.command])
        }
    }
}
