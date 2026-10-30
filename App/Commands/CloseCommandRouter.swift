/// Decides what the single ⌘W menu item does.
///
/// ⌘W closes the current terminal tab while a terminal view has keyboard focus and a terminal tab exists, and the
/// active editor tab while an editor has keyboard focus and an editor tab is active; everywhere else it is the
/// system's Close (window) command. With no window there is nothing to close, so the item is disabled (as the system
/// item would be). Only one view has keyboard focus, so the terminal and editor cases never compete; the terminal
/// case is checked first.
enum CloseCommandRouter {
    enum Route: Equatable {
        case closeTerminalTab
        case closeEditorTab
        case closeWindow
        /// Nothing to close: the menu item is disabled.
        case none

        /// Whether the ⌘W item reads Close Tab (a terminal or editor tab) rather than Close.
        var closesTab: Bool {
            self == .closeTerminalTab || self == .closeEditorTab
        }
    }

    /// `hasWindow` is whether the app has a key or main window, evaluated by the caller (the menu command).
    static func route(
        terminalFocused: Bool,
        hasTerminalTabs: Bool,
        editorFocused: Bool,
        hasEditorTab: Bool,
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
        return .closeWindow
    }
}
