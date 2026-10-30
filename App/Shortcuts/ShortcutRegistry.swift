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
        case .findNext:
            // ⌘G, ⇧⌘G and ⌘E: the system Find Next / Find Previous / Use Selection for Find shortcuts, which
            // SwiftUI's Edit menu does not provide either (`EditorCommands` adds them next to Find…).
            Shortcut(key: "g", modifiers: [.command])
        case .findPrevious:
            Shortcut(key: "g", modifiers: [.command, .shift])
        case .useSelectionForFind:
            Shortcut(key: "e", modifiers: [.command])
        case .selectNextTab:
            // ⇧⌘] / ⇧⌘[, Safari's and Xcode's tab keys; no other Kite item uses them. Disabled unless an editor has
            // focus, so the terminal receives them otherwise.
            Shortcut(key: "]", modifiers: [.command, .shift])
        case .selectPreviousTab:
            Shortcut(key: "[", modifiers: [.command, .shift])
        case .selectNextTabAlternate:
            // ⌃Tab / ⌃⇧Tab: handled only by the focused editor (never a menu key equivalent).
            Shortcut(key: KeyEquivalent.tab.character, modifiers: [.control])
        case .selectPreviousTabAlternate:
            Shortcut(key: KeyEquivalent.tab.character, modifiers: [.control, .shift])
        case .quickOpen:
            // ⌘P, as in Xcode / VS Code. SwiftUI's File menu has Print… on ⌘P; Kite prints nothing, so
            // `SearchCommands` replaces that group and only one ⌘P item exists. A menu key equivalent is offered to
            // the main menu (`NSApp.mainMenu.performKeyEquivalent`) before the focused view's `keyDown`, and the
            // terminal view does not claim ⌘P in `performKeyEquivalent` (`TerminalMenuKeyEquivalentTests`), so ⌘P
            // never reaches the shell. Enabled only in a project window.
            Shortcut(key: "p", modifiers: [.command])
        case .findInFiles:
            // ⇧⌘F, VS Code's Find in Files; no other Kite item uses it (Find… is ⌘F). A menu item in the Edit menu,
            // so like ⌘P it reaches the menu before the terminal. Enabled only in a project window.
            Shortcut(key: "f", modifiers: [.command, .shift])
        case .codeFontBigger:
            // ⌘+ / ⌘− / ⌘0, the zoom keys of Xcode, Terminal.app and browsers; no other Kite or SwiftUI default item
            // uses them (`ViewMenuTests`). Like ⌘P they reach the main menu before the terminal, which declines them
            // (`TerminalZoomKeyEquivalentTests`), so they never reach the shell.
            Shortcut(key: "+", modifiers: [.command])
        case .codeFontBiggerAlternate:
            Shortcut(key: "=", modifiers: [.command])
        case .codeFontSmaller:
            Shortcut(key: "-", modifiers: [.command])
        case .codeFontActualSize:
            Shortcut(key: "0", modifiers: [.command])
        }
    }
}
