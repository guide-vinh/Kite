/// An assistant line's token usage: the three input counts that make up the context in use (Claude Code's own
/// statusline formula, S52 research).
struct ClaudeTranscriptUsage: Decodable, Sendable, Equatable {
    let inputTokens: Int?
    let cacheCreationInputTokens: Int?
    let cacheReadInputTokens: Int?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case inputTokens = "input_tokens"
        case cacheCreationInputTokens = "cache_creation_input_tokens"
        case cacheReadInputTokens = "cache_read_input_tokens"
    }

    /// Input + cache creation + cache read: the context in use after this response.
    var contextTokens: Int {
        (inputTokens ?? 0) + (cacheCreationInputTokens ?? 0) + (cacheReadInputTokens ?? 0)
    }
}
