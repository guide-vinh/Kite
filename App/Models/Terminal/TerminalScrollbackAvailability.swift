import Foundation

/// What the terminal's scrollback items (KX-03: Scroll Page Up / Down, Scroll to Top / Bottom) can do now, from the key
/// window's focused terminal: nothing without a focused terminal or while it shows the alternate screen (a full-screen
/// program has no scrollback); otherwise they move its view.
enum TerminalScrollbackAvailability: Equatable, Sendable {
    /// No terminal of the key window has keyboard focus.
    case noFocus
    /// The focused terminal shows the alternate screen.
    case alternateScreen
    /// The focused terminal shows its main screen and scrollback.
    case available

    var isAvailable: Bool {
        self == .available
    }

    /// Why the items are disabled, for their help tag; `nil` when they can act.
    func reason(bundle: Bundle = .main, locale: Locale = .current) -> String? {
        switch self {
        case .noFocus:
            String(localized: "terminal.menu.needsTerminalFocus", table: "Terminal", bundle: bundle, locale: locale)
        case .alternateScreen:
            String(localized: "terminal.menu.needsMainScreen", table: "Terminal", bundle: bundle, locale: locale)
        case .available:
            nil
        }
    }
}
