import SwiftUI

/// The one place where keyboard shortcuts are defined. Views and commands read shortcuts only from here.
enum ShortcutRegistry {
    static func shortcut(for action: ShortcutAction) -> Shortcut {
        switch action {
        case .openFolder:
            Shortcut(key: "o", modifiers: [.command])
        case .newTerminalTab:
            // ⌘T: free in Kite (project windows disallow window tabbing). See `TerminalCommands`.
            Shortcut(key: "t", modifiers: [.command])
        case .closeTerminalTab:
            // ⌘W: also the system Close shortcut. The system item is replaced by one routed item, so only one ⌘W
            // menu item exists (see `TerminalCommands`, `CloseCommandRouter`).
            Shortcut(key: "w", modifiers: [.command])
        case .renameItem:
            // Return, as in Finder; local to the focused tree list (`onKeyPress`), never a menu key equivalent.
            Shortcut(key: KeyEquivalent.return.character, modifiers: [])
        case .moveToTrash:
            // ⌘⌫, as in Finder. The menu item is disabled unless the tree has focus (`TrashCommandRouter`).
            Shortcut(key: KeyEquivalent.delete.character, modifiers: [.command])
        case .save:
            // ⌘S, the system Save shortcut; the system Save item is gone (`TerminalCommands` replaces `.saveItem`).
            Shortcut(key: "s", modifiers: [.command])
        case .find:
            // ⌘F, the system Find shortcut. SwiftUI's Edit menu has no Find item, so `EditorCommands` adds one.
            Shortcut(key: "f", modifiers: [.command])
        }
    }
}
