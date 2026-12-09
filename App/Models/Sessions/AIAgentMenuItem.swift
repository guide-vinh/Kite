import Foundation

/// One item of the sparkle's agent menu (`AIAgentSelection.menuItems`, step 50 A2): enabled while the agent can start,
/// with a checkmark on the one the sparkle starts.
struct AIAgentMenuItem: Sendable, Equatable, Identifiable {
    enum State: Sendable, Equatable {
        /// Found on the login shell's PATH, or not checked yet / undetermined: offered.
        case available
        /// The login shell has no such command: shown disabled with "not found".
        case notFound
        /// Custom without a command of its own: shown disabled with "set in Settings".
        case notSet
    }

    let agent: AIAgentChoice
    let state: State
    /// The sparkle starts this agent (the menu shows it checked).
    let isSparkleAgent: Bool

    var id: AIAgentChoice {
        agent
    }

    var isEnabled: Bool {
        state == .available
    }

    /// "Claude Code", "Codex — not found", "Custom — set it in Settings → General" (`Terminal` table). `bundle`
    /// selects the string table.
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let name = agent.title(bundle: bundle, locale: locale)
        switch state {
        case .available:
            return name
        case .notFound:
            return String(
                localized: "terminal.agent.notFound", defaultValue: "\(name) — not found",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case .notSet:
            return String(
                localized: "terminal.agent.notSet", defaultValue: "\(name) — set it in Settings → General",
                table: "Terminal", bundle: bundle, locale: locale
            )
        }
    }
}
