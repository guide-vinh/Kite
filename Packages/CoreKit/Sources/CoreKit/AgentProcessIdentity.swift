import Foundation

/// The AI agent process in a terminal's foreground group: its pid and its start time (libproc), never its arguments.
/// The start time guards against a reused pid (DECISIONS 2026-11-21, D4).
public struct AgentProcessIdentity: Sendable, Equatable, Hashable {
    public let pid: Int32
    public let startedAt: Date
    public let kind: AgentToolKind

    public init(pid: Int32, startedAt: Date, kind: AgentToolKind) {
        self.pid = pid
        self.startedAt = startedAt
        self.kind = kind
    }
}
