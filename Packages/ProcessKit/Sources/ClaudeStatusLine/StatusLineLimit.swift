/// One rate limit window in the status line JSON.
struct StatusLineLimit: Decodable, Sendable, Equatable {
    let usedPercentage: Double?
    /// Epoch seconds.
    let resetsAt: Double?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case usedPercentage = "used_percentage"
        case resetsAt = "resets_at"
    }
}
