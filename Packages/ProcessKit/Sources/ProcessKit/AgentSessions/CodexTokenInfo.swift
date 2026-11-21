/// A `token_count` event's `info`: the last turn's usage and the model's context window.
struct CodexTokenInfo: Decodable, Sendable, Equatable {
    let lastTokenUsage: CodexTokenUsage?
    let modelContextWindow: Int?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case lastTokenUsage = "last_token_usage"
        case modelContextWindow = "model_context_window"
    }
}
