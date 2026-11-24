import Foundation

/// Context tokens in use, and the model's window when known (never guessed).
public struct AgentContextUsage: Sendable, Equatable {
    public let usedTokens: Int
    public let windowTokens: Int?

    public init(usedTokens: Int, windowTokens: Int?) {
        self.usedTokens = usedTokens
        self.windowTokens = windowTokens
    }

    /// 0…1, or `nil` without a window.
    public var fraction: Double? {
        guard let windowTokens, windowTokens > 0 else {
            return nil
        }
        return min(1, Double(usedTokens) / Double(windowTokens))
    }
}
