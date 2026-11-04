import SwiftUI

/// The one place where keyboard shortcuts are defined. Views and commands read shortcuts only from here.
///
/// `shortcut(for:)` is an exhaustive switch (a new action does not compile without a shortcut); the shortcuts
/// themselves are the private constants below, grouped by menu, each with the reason it was chosen.
enum ShortcutRegistry {
    static func shortcut(for action: ShortcutAction) -> Shortcut {
        switch action {
        case .openFolder: openFolder
        case .newTerminalTab: newTerminalTab
        case .closeTerminalTab: closeTerminalTab
        case .renameItem: renameItem
        case .moveToTrash: moveToTrash
        case .save: save
        case .find: find
        case .findNext: findNext
        case .findPrevious: findPrevious
        case .useSelectionForFind: useSelectionForFind
        case .selectNextTab: selectNextTab
        case .selectPreviousTab: selectPreviousTab
        case .selectNextTabAlternate: selectNextTabAlternate
        case .selectPreviousTabAlternate: selectPreviousTabAlternate
        case .quickOpen: quickOpen
        case .findInFiles: findInFiles
        case .codeFontBigger: codeFontBigger
        case .codeFontBiggerAlternate: codeFontBiggerAlternate
        case .codeFontSmaller: codeFontSmaller
        case .codeFontActualSize: codeFontActualSize
        case .goToProject1: goToProject(1)
        case .goToProject2: goToProject(2)
        case .goToProject3: goToProject(3)
        case .goToProject4: goToProject(4)
        case .goToProject5: goToProject(5)
        case .goToProject6: goToProject(6)
        case .goToProject7: goToProject(7)
        case .goToProject8: goToProject(8)
        case .goToProject9: goToProject(9)
        }
    }

    // MARK: File menu and file tree

    private static let openFolder = Shortcut(key: "o", modifiers: [.command])
    // ⌘T: free in Kite (project windows disallow window tabbing). See `TerminalCommands`.
    private static let newTerminalTab = Shortcut(key: "t", modifiers: [.command])
    // ⌘W: also the system Close shortcut. The system item is replaced by one routed item, so only one ⌘W
    // menu item exists (see `TerminalCommands`, `CloseCommandRouter`).
    private static let closeTerminalTab = Shortcut(key: "w", modifiers: [.command])
    /// Return, as in Finder; local to the focused tree list (`onKeyPress`), never a menu key equivalent.
    private static let renameItem = Shortcut(key: KeyEquivalent.return.character, modifiers: [])
    /// ⌘⌫, as in Finder. The menu item is disabled unless the tree has focus (`TrashCommandRouter`).
    private static let moveToTrash = Shortcut(key: KeyEquivalent.delete.character, modifiers: [.command])
    /// ⌘S, the system Save shortcut; the system Save item is gone (`TerminalCommands` replaces `.saveItem`).
    private static let save = Shortcut(key: "s", modifiers: [.command])
    /// ⌘P, as in Xcode / VS Code. SwiftUI's File menu has Print… on ⌘P; Kite prints nothing, so
    /// `SearchCommands` replaces that group and only one ⌘P item exists. A menu key equivalent is offered to
    /// the main menu (`NSApp.mainMenu.performKeyEquivalent`) before the focused view's `keyDown`, and the
    /// terminal view does not claim ⌘P in `performKeyEquivalent` (`TerminalMenuKeyEquivalentTests`), so ⌘P
    /// never reaches the shell. Enabled only in a project window.
    private static let quickOpen = Shortcut(key: "p", modifiers: [.command])

    // MARK: Edit menu (find)

    /// ⌘F, the system Find shortcut. SwiftUI's Edit menu has no Find item, so `EditorCommands` adds one.
    private static let find = Shortcut(key: "f", modifiers: [.command])
    // ⌘G, ⇧⌘G and ⌘E: the system Find Next / Find Previous / Use Selection for Find shortcuts, which
    // SwiftUI's Edit menu does not provide either (`EditorCommands` adds them next to Find…).
    private static let findNext = Shortcut(key: "g", modifiers: [.command])
    private static let findPrevious = Shortcut(key: "g", modifiers: [.command, .shift])
    private static let useSelectionForFind = Shortcut(key: "e", modifiers: [.command])
    // ⇧⌘F, VS Code's Find in Files; no other Kite item uses it (Find… is ⌘F). A menu item in the Edit menu,
    // so like ⌘P it reaches the menu before the terminal. Enabled only in a project window.
    private static let findInFiles = Shortcut(key: "f", modifiers: [.command, .shift])

    // MARK: Window menu (editor tabs)

    // ⇧⌘] / ⇧⌘[, Safari's and Xcode's tab keys; no other Kite item uses them. Disabled unless an editor has
    // focus, so the terminal receives them otherwise.
    private static let selectNextTab = Shortcut(key: "]", modifiers: [.command, .shift])
    private static let selectPreviousTab = Shortcut(key: "[", modifiers: [.command, .shift])
    // ⌃Tab / ⌃⇧Tab: handled only by the focused editor (never a menu key equivalent).
    private static let selectNextTabAlternate = Shortcut(key: KeyEquivalent.tab.character, modifiers: [.control])
    private static let selectPreviousTabAlternate = Shortcut(
        key: KeyEquivalent.tab.character, modifiers: [.control, .shift]
    )

    // MARK: View menu (code font size)

    // ⌘+ / ⌘− / ⌘0, the zoom keys of Xcode, Terminal.app and browsers; no other Kite or SwiftUI default item
    // uses them (`ViewMenuTests`). Like ⌘P they reach the main menu before the terminal, which declines them
    // (`TerminalZoomKeyEquivalentTests`), so they never reach the shell.
    private static let codeFontBigger = Shortcut(key: "+", modifiers: [.command])
    private static let codeFontBiggerAlternate = Shortcut(key: "=", modifiers: [.command])
    private static let codeFontSmaller = Shortcut(key: "-", modifiers: [.command])
    private static let codeFontActualSize = Shortcut(key: "0", modifiers: [.command])

    // MARK: Window menu (project rail)

    /// ⌥⌘1…⌥⌘9 (project rail spec §4): ⌘1…9 are JetBrains tool windows and ⌃1…9 Mission Control's desktops; no
    /// other Kite item uses ⌥⌘digit. Like ⌘P they reach the main menu before the terminal, which declines them
    /// (`TerminalProjectKeyEquivalentTests`). ⌘` stays the system's window cycling.
    private static func goToProject(_ slot: Int) -> Shortcut {
        Shortcut(key: Character(String(slot)), modifiers: [.option, .command])
    }
}
