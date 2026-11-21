/// A rollout line's `payload`: the event type, the session's folder and start (`session_meta`), the model
/// (`turn_context`) and the token counts (`token_count`). Every other payload field is left undecoded.
struct CodexRolloutPayload: Decodable, Sendable, Equatable {
    /// For `event_msg` lines, e.g. `token_count`.
    let type: String?
    let cwd: String?
    let timestamp: AgentRecordedTime?
    let model: String?
    let info: CodexTokenInfo?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case type
        case cwd
        case timestamp
        case model
        case info
    }
}
