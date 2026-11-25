import Foundation

/// Which AI coding CLI runs in a terminal tab (step 52 session facts).
public enum AgentToolKind: Sendable, Equatable, CaseIterable {
    case claude
    case codex

    /// The Codex CLI's command (the one place it is defined; Claude Code's is `AISessionCommand.defaultCommand`).
    public static let codexCommand = "codex"

    /// The CLI's command, the first word of every line Kite types for it.
    public var command: String {
        switch self {
        case .claude: AISessionCommand.defaultCommand
        case .codex: Self.codexCommand
        }
    }
}
