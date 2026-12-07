import Foundation

/// What one Claude Code process last reported, as stored: per window the percentage, the reset time and when that value
/// was first seen. Nothing else of the status line JSON is kept.
public struct UsageRecord: Codable, Sendable, Equatable {
    public struct Window: Codable, Sendable, Equatable {
        /// 0…100.
        public let usedPercent: Double
        /// Epoch seconds.
        public let resetsAt: Double
        /// Epoch seconds.
        public let seenAt: Double

        enum CodingKeys: String, CodingKey, CaseIterable {
            case usedPercent
            case resetsAt
            case seenAt
        }
    }

    public var fiveHour: Window?
    public var sevenDay: Window?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case fiveHour
        case sevenDay
    }

    static let fullPercent = 100.0

    /// This record after the process reported `limits` at `now`. A value that did not change keeps its time: a status
    /// line also runs on a timer in an idle session, and that must not make an old value the newest. A window that is
    /// absent (none yet, or dropped after its reset) keeps the stored one, whose reset time says it is over.
    func updated(with limits: StatusLineInput.RateLimits, now: Date) -> UsageRecord {
        UsageRecord(
            fiveHour: Self.window(limits.fiveHour, stored: fiveHour, now: now),
            sevenDay: Self.window(limits.sevenDay, stored: sevenDay, now: now)
        )
    }

    private static func window(_ limit: StatusLineLimit?, stored: Window?, now: Date) -> Window? {
        guard let used = limit?.usedPercentage, let resetsAt = limit?.resetsAt, used.isFinite, resetsAt.isFinite,
              resetsAt > 0
        else {
            return stored
        }
        let percent = min(max(used, 0), fullPercent)
        if let stored, stored.usedPercent == percent, stored.resetsAt == resetsAt {
            return stored
        }
        return Window(usedPercent: percent, resetsAt: resetsAt, seenAt: now.timeIntervalSince1970)
    }
}
