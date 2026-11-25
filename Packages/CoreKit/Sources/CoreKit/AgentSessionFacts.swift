import Foundation

/// What the AI tool's own local session files say about one running session (DECISIONS 2026-11-21, D1). Never holds
/// message text, prompts or tool input/output.
public struct AgentSessionFacts: Sendable, Equatable {
    /// The session's state as the tool records it; `nil` when the files do not say (Codex has no waiting state).
    public var status: AgentSessionStatus?
    /// When `status` last changed, if recorded.
    public var statusSince: Date?
    /// The model id of the last assistant turn, e.g. "claude-opus-5-5".
    public var model: String?
    /// Context in use; `nil` when unknown or the Codex match is ambiguous (D3).
    public var context: AgentContextUsage?
    /// The tool name of the last tool call still without a result (e.g. "Bash"); never its input.
    public var currentTool: String?
    /// The newest transcript entry's timestamp.
    public var lastActivity: Date?
    /// The tool's own id of the session (G4, Resume after quit): Claude Code's pid file `sessionId`, Codex's
    /// `session_meta` id; `nil` when not recorded or not a safe id (ASCII letters, numerals and `-`).
    public var sessionID: String?

    public init(
        status: AgentSessionStatus? = nil,
        statusSince: Date? = nil,
        model: String? = nil,
        context: AgentContextUsage? = nil,
        currentTool: String? = nil,
        lastActivity: Date? = nil,
        sessionID: String? = nil
    ) {
        self.status = status
        self.statusSince = statusSince
        self.model = model
        self.context = context
        self.currentTool = currentTool
        self.lastActivity = lastActivity
        self.sessionID = sessionID
    }
}
