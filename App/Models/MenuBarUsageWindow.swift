import CoreKit
import Foundation

/// One usage limit window as the menu bar shows it at a moment: its current percentage, or none once it has reset.
struct MenuBarUsageWindow: Sendable, Equatable {
    enum Kind: Sendable, Equatable {
        case fiveHours
        case week
    }

    let kind: Kind
    /// 0…100, whole, rounded down (99.6 % is not used up yet); `nil` from the reset time on: the old value says nothing
    /// about the new window.
    let percent: Int?
    let resetsAt: Date

    /// Room for binary fractions: 29 may come as 28.999999.
    private static let roundingSlack = 1e-6
    private static let full = 100.0

    init(_ kind: Kind, _ window: UsageWindow, now: Date) {
        self.kind = kind
        percent = now < window.resetsAt ? Int(window.usedPercent + Self.roundingSlack) : nil
        resetsAt = window.resetsAt
    }

    /// From `Limits.accountUsageNearPercent` on.
    var isNearLimit: Bool {
        percent.map { $0 >= Limits.accountUsageNearPercent } ?? false
    }

    /// The bar's filled share, 0…1; empty after the reset.
    var fraction: Double {
        Double(percent ?? 0) / Self.full
    }
}
