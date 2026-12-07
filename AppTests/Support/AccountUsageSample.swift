import CoreKit
import Foundation
@testable import Kite

/// Sample account usage for tests and renders, on Monday 2026-12-07 at 14:05 (GMT): the 5-hour window resets at 16:40,
/// the week on Thursday at 10:00.
enum AccountUsageSample: String, CaseIterable, Sendable {
    case normal, nearLimit, stale, noData, twoTools, weekNear, bothNear, weekNearStale, reset, weekOnly

    static let now = time(hour: 14, minute: 5)
    static let timeZone = TimeZone.gmt
    private static let monday = Date(timeIntervalSince1970: 1_796_601_600)

    static func time(day: Double = 0, hour: Double, minute: Double = 0) -> Date {
        monday.addingTimeInterval(((day * 24 + hour) * 60 + minute) * 60)
    }

    static func account(
        fiveHours: Double?, week: Double?, seenAt: Date = time(hour: 14), resetsAt: Date = time(hour: 16, minute: 40)
    ) -> AccountUsage {
        AccountUsage(
            fiveHours: fiveHours.map { UsageWindow(usedPercent: $0, resetsAt: resetsAt, seenAt: seenAt) },
            week: week.map { UsageWindow(usedPercent: $0, resetsAt: time(day: 3, hour: 10), seenAt: seenAt) }
        )
    }

    var usage: [AgentToolKind: AccountUsage] {
        let old = Self.time(hour: 12, minute: 20)
        return switch self {
        case .normal: [.claude: Self.account(fiveHours: 62, week: 38)]
        case .nearLimit: [.claude: Self.account(fiveHours: 91, week: 57)]
        case .stale: [.claude: Self.account(fiveHours: 62, week: 38, seenAt: old)]
        case .noData: [:]
        case .twoTools: [.claude: Self.account(fiveHours: 62, week: 38), .codex: Self.account(fiveHours: 24, week: 71)]
        case .weekNear: [.claude: Self.account(fiveHours: 34, week: 92)]
        case .bothNear: [.claude: Self.account(fiveHours: 91, week: 96)]
        case .weekNearStale: [.claude: Self.account(fiveHours: 34, week: 92, seenAt: old)]
        case .reset: [.claude: Self.account(fiveHours: 88, week: 38, seenAt: old, resetsAt: Self.time(hour: 13))]
        case .weekOnly: [.codex: Self.account(fiveHours: nil, week: 45)]
        }
    }

    var accounts: [MenuBarUsageAccount] {
        TerminalAgentKind.allCases.compactMap { tool in
            usage[tool.toolKind].flatMap { MenuBarUsageAccount(tool: tool, usage: $0, now: Self.now) }
        }
    }

    /// A view model that has read this sample.
    @MainActor
    func viewModel(store: any SettingsStore) async -> AccountUsageViewModel {
        let viewModel = AccountUsageViewModel(
            store: store, reader: FakeAccountUsageReader(usage), clock: { Self.now },
            sleep: { _ in throw CancellationError() }
        )
        await viewModel.refresh()
        return viewModel
    }
}
