import CoreKit
import Foundation

/// What New AI Session starts (step 50 A2, Supervisor decision 5): Claude Code, Codex, or the user's own command from
/// Settings → General ("Custom"). Stored as the default agent and the last-used agent (`AppSettings`).
enum AIAgentChoice: String, Codable, Sendable, CaseIterable {
    case claudeCode
    case codex
    case custom

    /// The Codex CLI's command (defined once, in `AgentToolKind`; Claude Code's is `AISessionCommand.defaultCommand`).
    static let codexCommand = AgentToolKind.codexCommand

    /// The settings value the agent's line is built from: the fixed command of Claude Code or Codex, or the user's
    /// custom command (validated by `AISessionCommand`).
    func settingsValue(customCommand: String) -> String {
        switch self {
        case .claudeCode: AISessionCommand.defaultCommand
        case .codex: Self.codexCommand
        case .custom: customCommand
        }
    }

    /// The tool the login shell is asked about before the menu lists the agent; `nil` for Custom (always offered once
    /// its command is set; its own check runs when it starts, as before).
    var toolName: String? {
        switch self {
        case .claudeCode: AISessionCommand.defaultCommand
        case .codex: Self.codexCommand
        case .custom: nil
        }
    }

    /// The name in the menu, in Settings and in the sparkle's tooltip (`Terminal` table). `bundle` selects the
    /// string table (a language's `.lproj` in tests and in Settings).
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .claudeCode:
            String(localized: "terminal.agent.claudeCode", table: "Terminal", bundle: bundle, locale: locale)
        case .codex:
            String(localized: "terminal.agent.codex", table: "Terminal", bundle: bundle, locale: locale)
        case .custom:
            String(localized: "terminal.agent.custom", table: "Terminal", bundle: bundle, locale: locale)
        }
    }

    /// Whether `customCommand` (the raw Settings value) sets a command of its own: not empty once trimmed, and not
    /// Claude Code's own command (the field's default, which the Claude Code item already starts).
    static func isCustomCommandSet(_ customCommand: String) -> Bool {
        let trimmed = customCommand.trimmingCharacters(in: .whitespaces)
        return !trimmed.isEmpty && trimmed != AISessionCommand.defaultCommand
    }
}
