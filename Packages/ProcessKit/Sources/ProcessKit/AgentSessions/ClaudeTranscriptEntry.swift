/// One line of a Claude Code transcript, the D1 fields only (DECISIONS 2026-11-21): no message text, prompt, tool
/// input or tool result is declared, so none is decoded (`AgentSessionFactsGuardTests`).
struct ClaudeTranscriptEntry: Decodable, Sendable, Equatable {
    /// `user`, `assistant`, `system`, …
    let type: String?
    /// For `system` lines, e.g. `api_error`.
    let subtype: String?
    let isSidechain: Bool?
    let timestamp: AgentRecordedTime?
    let isApiErrorMessage: Bool?
    let message: ClaudeTranscriptMessage?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case type
        case subtype
        case isSidechain
        case timestamp
        case isApiErrorMessage
        case message
    }
}
