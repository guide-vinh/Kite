import CoreKit
import Foundation

/// One window of Codex's `rate_limits`.
struct CodexRateLimitWindow: Decodable, Sendable, Equatable {
    /// 0…100.
    let usedPercent: Double?
    let windowMinutes: Double?
    /// Epoch seconds; `nil` in older versions (the window is then unknown).
    let resetsAt: Double?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case usedPercent = "used_percent"
        case windowMinutes = "window_minutes"
        case resetsAt = "resets_at"
    }

    private static let fiveHourMinutes = 300.0
    private static let weekMinutes = 10080.0
    /// Codex has also written 299 and 10079.
    private static let toleranceMinutes = 5.0

    var isFiveHours: Bool {
        isAbout(Self.fiveHourMinutes)
    }

    var isWeek: Bool {
        isAbout(Self.weekMinutes)
    }

    func window(seenAt: Date) -> UsageWindow? {
        guard let usedPercent, let resetsAt, resetsAt > 0 else {
            return nil
        }
        return UsageWindow(
            usedPercent: usedPercent, resetsAt: Date(timeIntervalSince1970: resetsAt), seenAt: seenAt
        )
    }

    private func isAbout(_ minutes: Double) -> Bool {
        windowMinutes.map { abs($0 - minutes) <= Self.toleranceMinutes } ?? false
    }
}
