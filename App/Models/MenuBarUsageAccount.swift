import CoreKit
import Foundation

/// One AI tool's account usage as the menu bar shows it at a moment. `nil` when nothing current is known (no report, or
/// every reported window has reset).
struct MenuBarUsageAccount: Sendable, Equatable {
    let tool: TerminalAgentKind
    /// The windows the tool reported, 5 hours before the week.
    let windows: [MenuBarUsageWindow]
    /// When the newest value was reported, only once it is old (`Timing.accountUsageStaleAfter`).
    let updatedAt: Date?

    init?(tool: TerminalAgentKind, usage: AccountUsage, now: Date) {
        windows = [
            usage.fiveHours.map { MenuBarUsageWindow(.fiveHours, $0, now: now) },
            usage.week.map { MenuBarUsageWindow(.week, $0, now: now) },
        ].compactMap(\.self)
        guard windows.contains(where: { $0.percent != nil }),
              let seenAt = [usage.fiveHours?.seenAt, usage.week?.seenAt].compactMap(\.self).max()
        else {
            return nil
        }
        self.tool = tool
        updatedAt = now.timeIntervalSince(seenAt) >= Timing.accountUsageStaleAfter ? seenAt : nil
    }

    var isStale: Bool {
        updatedAt != nil
    }

    func window(_ kind: MenuBarUsageWindow.Kind) -> MenuBarUsageWindow? {
        windows.first { $0.kind == kind }
    }
}
