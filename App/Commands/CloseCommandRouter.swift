/// Decides what the single ⌘W menu item does (DECISIONS 2026-11-09, which replaced the rule of step 7c).
///
/// ⌘W closes the current terminal tab while a terminal view has keyboard focus and a terminal tab exists. Otherwise
/// it closes the active editor tab while an editor has keyboard focus, and also with the keyboard outside both terminal
/// and editor (the Changes list, the commit message, the file tree) provided the project window is in front. A
/// focused terminal with no tabs never closes an editor tab. In every other case it is the system's Close (window)
/// command. With no window there is nothing to close, so the item is disabled (as the system item would be). Only one
/// view has keyboard focus, so the terminal and editor cases never compete; the terminal case is checked first.
enum CloseCommandRouter {
    enum Route: Equatable {
        case closeTerminalTab
        case closeEditorTab
        case closeWindow
        /// Nothing to close (no key or main window): the action does nothing.
        case none

        /// Whether the ⌘W item reads Close Tab (a terminal or editor tab) rather than Close.
        var closesTab: Bool {
            self == .closeTerminalTab || self == .closeEditorTab
        }
    }

    /// `hasWindow` is whether the app has a key or main window, evaluated by the caller (the menu command).
    /// `isProjectWindowFront` is whether the key window is the project window of the tabs asked about, with no card
    /// open over its content (`WorkspaceViewModel.isFrontForCloseCommand`): a tab is never closed behind Settings, a
    /// sheet, a popover or a card.
    static func route(
        terminalFocused: Bool,
        hasTerminalTabs: Bool,
        editorFocused: Bool,
        hasEditorTab: Bool,
        isProjectWindowFront: Bool,
        hasWindow: Bool
    ) -> Route {
        guard hasWindow else {
            return .none
        }
        if terminalFocused, hasTerminalTabs {
            return .closeTerminalTab
        }
        if editorFocused, hasEditorTab {
            return .closeEditorTab
        }
        if !terminalFocused, hasEditorTab, isProjectWindowFront {
            return .closeEditorTab
        }
        return .closeWindow
    }
}
