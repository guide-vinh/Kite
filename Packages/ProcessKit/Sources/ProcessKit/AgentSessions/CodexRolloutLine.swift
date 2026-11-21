/// One line of a Codex rollout (`{timestamp, type, payload}`), the D1 fields only (DECISIONS 2026-11-21): no message
/// text, instructions, tool call arguments or output is declared.
struct CodexRolloutLine: Decodable, Sendable, Equatable {
    let timestamp: AgentRecordedTime?
    /// `session_meta`, `turn_context`, `event_msg`, `response_item`, …
    let type: String?
    let payload: CodexRolloutPayload?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case timestamp
        case type
        case payload
    }

    static let sessionMetaType = "session_meta"
    static let turnContextType = "turn_context"
    static let eventType = "event_msg"
    static let tokenCountEvent = "token_count"
}
