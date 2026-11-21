/// A Codex token usage record; only its total (the context in use after the turn) is decoded.
struct CodexTokenUsage: Decodable, Sendable, Equatable {
    let totalTokens: Int?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case totalTokens = "total_tokens"
    }
}
