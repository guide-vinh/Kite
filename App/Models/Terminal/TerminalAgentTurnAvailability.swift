import Foundation

/// What View > Previous / Next Agent Turn can do now (G7, FR-TERM-104), from the key window's focused terminal: none
/// without a focused terminal or on a session that keeps no agent-turn marks; otherwise they act (and do
/// nothing while there is no turn that way).
enum TerminalAgentTurnAvailability: Equatable, Sendable {
    /// No terminal of the key window has keyboard focus.
    case noFocus
    /// The focused terminal's session keeps no agent-turn marks (`supportsAgentTurns` is false).
    case sessionKeepsNoTurns
    /// The focused terminal keeps agent-turn marks.
    case available

    var isAvailable: Bool {
        self == .available
    }

    /// Why the items are disabled, for their help tag; `nil` when they can act.
    func reason(bundle: Bundle = .main, locale: Locale = .current) -> String? {
        switch self {
        case .noFocus:
            String(localized: "terminal.menu.needsTerminalFocus", table: "Terminal", bundle: bundle, locale: locale)
        case .sessionKeepsNoTurns:
            String(
                localized: "terminal.menu.sessionKeepsNoAgentTurns",
                table: "Terminal",
                bundle: bundle,
                locale: locale
            )
        case .available:
            nil
        }
    }
}
