/// A rollout line's `payload`: the event type, the session's id, folder and start (`session_meta`), the model
/// (`turn_context`), and the token counts and account usage (`token_count`). Every other payload field is left
/// undecoded.
struct CodexRolloutPayload: Decodable, Sendable, Equatable {
    /// For `event_msg` lines, e.g. `token_count`.
    let type: String?
    /// The session's id (`session_meta`, G4: what `codex resume <id>` takes).
    let id: String?
    let cwd: String?
    let timestamp: AgentRecordedTime?
    let model: String?
    let info: CodexTokenInfo?
    let rateLimits: CodexRateLimits?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case type
        case id
        case cwd
        case timestamp
        case model
        case info
        case rateLimits = "rate_limits"
    }
}
