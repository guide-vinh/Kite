/// A transcript line's `message`: the model, the stop reason, the usage and the content blocks' kinds and tool ids
/// (`ClaudeContentBlock`); never a block's text, input or result.
struct ClaudeTranscriptMessage: Decodable, Sendable, Equatable {
    let model: String?
    let stopReason: String?
    let usage: ClaudeTranscriptUsage?
    /// Empty when the content is a plain string (a user prompt): that string is not decoded.
    let content: ClaudeContentBlocks?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case model
        case stopReason = "stop_reason"
        case usage
        case content
    }
}
