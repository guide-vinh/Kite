import Foundation

/// Which AI coding CLI runs in a terminal tab (step 52 session facts).
public enum AgentToolKind: Sendable, Equatable {
    case claude
    case codex
}
