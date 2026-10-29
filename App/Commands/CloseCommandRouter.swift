/// Decides what the single ⌘W menu item does.
///
/// ⌘W closes the current terminal tab only while a terminal view has keyboard focus and a tab exists;
/// everywhere else it is the system's Close (window) command.
enum CloseCommandRouter {
    enum Route: Equatable {
        case closeTab
        case closeWindow
    }

    static func route(terminalFocused: Bool, hasTabs: Bool) -> Route {
        terminalFocused && hasTabs ? .closeTab : .closeWindow
    }
}
