/// A `token_count` event's `rate_limits`: the account's windows. Codex names no window; its length does.
struct CodexRateLimits: Decodable, Sendable, Equatable {
    /// The account-wide limit's id. Other ids are limits of single models.
    static let accountLimitID = "codex"

    /// `nil` in older versions, which report only the account-wide limit.
    let limitID: String?
    let primary: CodexRateLimitWindow?
    let secondary: CodexRateLimitWindow?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case limitID = "limit_id"
        case primary
        case secondary
    }

    var windows: [CodexRateLimitWindow] {
        limitID == nil || limitID == Self.accountLimitID ? [primary, secondary].compactMap(\.self) : []
    }
}
