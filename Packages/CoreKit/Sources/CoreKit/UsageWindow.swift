import Foundation

/// One usage limit window of an AI tool's account, as the tool last reported it.
public struct UsageWindow: Sendable, Equatable {
    private static let fullPercent = 100.0

    /// The share used, 0…100.
    public let usedPercent: Double
    /// When the window starts anew: from then on `usedPercent` says nothing about the current usage.
    public let resetsAt: Date
    /// When this value was first reported.
    public let seenAt: Date

    /// `usedPercent` is 0…100; a value outside is cut to that range.
    public init(usedPercent: Double, resetsAt: Date, seenAt: Date) {
        self.usedPercent = min(max(usedPercent, 0), Self.fullPercent)
        self.resetsAt = resetsAt
        self.seenAt = seenAt
    }

    /// The share used, 0…1.
    public var fraction: Double {
        usedPercent / Self.fullPercent
    }

    /// The newer of two reports of the same window; seen at the same time, the higher one (usage only grows).
    public static func newest(_ first: UsageWindow?, _ second: UsageWindow?) -> UsageWindow? {
        guard let first, let second else {
            return first ?? second
        }
        if first.seenAt == second.seenAt {
            return first.usedPercent >= second.usedPercent ? first : second
        }
        return first.seenAt > second.seenAt ? first : second
    }
}
