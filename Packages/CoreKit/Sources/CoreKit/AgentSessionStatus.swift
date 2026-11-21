import Foundation

/// A session's state from the tool's files.
public enum AgentSessionStatus: Sendable, Equatable {
    case working
    case waiting(AgentWaitReason)
    case idle
    /// The last turn ended with an API error and nothing came after it.
    case failed
}
