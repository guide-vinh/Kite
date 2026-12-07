import ClaudeStatusLine
import CoreKit
import Foundation

/// The AI tools' account usage from local files: Claude Code's from the records Kite's status line recorder writes
/// (`UsageRecordFolder`), Codex's from its own rollouts (`AgentSessionFactsReader+CodexUsage`). Reads only percentages,
/// reset times and times.
public actor AccountUsageReader: AccountUsageReading {
    private static let recordLifetime = TimeInterval(ProcessKitLimits.usageRecordDays * 24 * 60 * 60)

    private let records: UsageRecordFolder?
    private let codex: AgentSessionFactsReader
    private let now: @Sendable () -> Date

    /// - Parameter records: the recorder's folder; `nil` when the app has none (no Claude Code usage then).
    public init(records: URL?, codex: AgentSessionFactsReader, now: @escaping @Sendable () -> Date = { Date() }) {
        self.records = records.map(UsageRecordFolder.init)
        self.codex = codex
        self.now = now
    }

    public func usage() async -> [AgentToolKind: AccountUsage] {
        let now = now()
        let usage = await [AgentToolKind.claude: claudeUsage(now: now), .codex: codex.codexUsage(now: now)]
        return usage.filter { !$0.value.isEmpty }
    }

    private func claudeUsage(now: Date) -> AccountUsage {
        guard let records else {
            return AccountUsage()
        }
        records.removeFiles(olderThan: now.addingTimeInterval(-Self.recordLifetime))
        return records.records().reduce(AccountUsage()) { usage, record in
            usage.merged(with: AccountUsage(
                fiveHours: record.fiveHour.map(Self.window), week: record.sevenDay.map(Self.window)
            ))
        }
    }

    private static func window(_ window: UsageRecord.Window) -> UsageWindow {
        UsageWindow(
            usedPercent: window.usedPercent, resetsAt: Date(timeIntervalSince1970: window.resetsAt),
            seenAt: Date(timeIntervalSince1970: window.seenAt)
        )
    }
}
