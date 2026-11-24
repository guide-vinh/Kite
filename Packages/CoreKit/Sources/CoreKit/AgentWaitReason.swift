import Foundation

/// Why a session waits for the user (Claude Code's `waitingFor`, mapped; unknown values are `.other`).
public enum AgentWaitReason: Sendable, Equatable {
    case permission
    case input
    case dialog
    case other
}
