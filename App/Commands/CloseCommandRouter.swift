/// Decides what the single ⌘W menu item does.
///
/// ⌘W closes the current terminal tab only while a terminal view has keyboard focus and a tab exists;
/// everywhere else it is the system's Close (window) command. With no window there is nothing to close, so the
/// item is disabled (as the system item would be).
enum CloseCommandRouter {
    enum Route: Equatable {
        case closeTab
        case closeWindow
        /// Nothing to close: the menu item is disabled.
        case none
    }

    /// `hasWindow` is whether the app has a key or main window, evaluated by the caller (the menu command).
    static func route(terminalFocused: Bool, hasTabs: Bool, hasWindow: Bool) -> Route {
        guard hasWindow else {
            return .none
        }
        return terminalFocused && hasTabs ? .closeTab : .closeWindow
    }
}
