import Foundation

/// What the terminal's command-block menu items can do now (brief 49 Peer 4, FR-TERM-22/23/27), from the key window's
/// focused terminal: none without a focused terminal; Clear Terminal and the prompt keys with one; the output items
/// only once its shell reported prompts (shell integration active).
enum TerminalCommandBlockAvailability: Equatable, Sendable {
    /// No terminal of the key window has keyboard focus.
    case noFocus
    /// A terminal has focus, but its shell sends no prompt marks (integration off, waiting, or not zsh).
    case needsShellIntegration
    /// A terminal has focus and its shell marks its prompts.
    case available

    /// Clear Terminal and the prompt items (they carry keys, so they act whenever a terminal has focus: the running
    /// program never receives ⌘↑ ⌘↓ ⌘K, plan 49 §7.4).
    var hasFocus: Bool {
        self != .noFocus
    }

    /// The output items (Select / Copy Output of Last Command).
    var hasPromptMarks: Bool {
        self == .available
    }

    /// Why an item that needs marks does nothing now, for its help tag; `nil` when it can act.
    func reasonWithoutMarks(bundle: Bundle = .main, locale: Locale = .current) -> String? {
        switch self {
        case .noFocus:
            String(localized: "terminal.menu.needsTerminalFocus", table: "Terminal", bundle: bundle, locale: locale)
        case .needsShellIntegration:
            String(localized: "terminal.menu.needsShellIntegration", table: "Terminal", bundle: bundle, locale: locale)
        case .available:
            nil
        }
    }

    /// Why Clear Terminal is disabled, for its help tag; `nil` when it can act.
    func reasonWithoutFocus(bundle: Bundle = .main, locale: Locale = .current) -> String? {
        hasFocus ? nil : reasonWithoutMarks(bundle: bundle, locale: locale)
    }
}
