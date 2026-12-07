import ClaudeStatusLine
import CoreKit
import Foundation

/// The AI tools' account usage from local files: Claude Code's from the records Kite's status line recorder writes
/// (`UsageRecordFolder`), Codex's from its own rollouts (`AgentSessionFactsReader+CodexUsage`). Reads only percentages,
/// reset times and times.
///
/// Which Claude Code value is shown and how old it is are two questions. The value that changed last wins: usage only
/// grows, so a session that repeats a lower one is behind. Its age counts from the last API response of a session that
/// reports it (`AgentSessionFactsReader.claudeLastResponse`), so a working session keeps an unchanged value current,
/// while a status line that runs again on a timer does not.
public actor AccountUsageReader: AccountUsageReading {
    private struct Response {
        let record: UsageRecord
        let date: Date
    }

    private static let recordLifetime = TimeInterval(ProcessKitLimits.usageRecordDays * 24 * 60 * 60)

    private let records: UsageRecordFolder?
    private let sessions: AgentSessionFactsReader
    private let processStart: @Sendable (Int32) -> Date?
    private let now: @Sendable () -> Date
    /// The last response found for a record: it still holds once the session has ended or started a new transcript.
    private var responses: [Int32: Response] = [:]

    /// - Parameter records: the recorder's folder; `nil` when the app has none (no Claude Code usage then).
    public init(records: URL?, sessions: AgentSessionFactsReader) {
        self.init(
            records: records, sessions: sessions, processStart: { ProcessBSDInfo(pid: $0)?.startedAt }, now: { Date() }
        )
    }

    init(
        records: URL?, sessions: AgentSessionFactsReader, processStart: @escaping @Sendable (Int32) -> Date?,
        now: @escaping @Sendable () -> Date
    ) {
        self.records = records.map(UsageRecordFolder.init)
        self.sessions = sessions
        self.processStart = processStart
        self.now = now
    }

    public func usage() async -> [AgentToolKind: AccountUsage] {
        let now = now()
        let usage = await [AgentToolKind.claude: claudeUsage(now: now), .codex: sessions.codexUsage(now: now)]
        return usage.filter { !$0.value.isEmpty }
    }

    private func claudeUsage(now: Date) async -> AccountUsage {
        guard let folder = records else {
            return AccountUsage()
        }
        folder.removeFiles(olderThan: now.addingTimeInterval(-Self.recordLifetime))
        let records = folder.records()
        responses = responses.filter { records[$0.key] == $0.value.record }
        let reports = records.mapValues { record in
            AccountUsage(fiveHours: record.fiveHour.map(Self.window), week: record.sevenDay.map(Self.window))
        }
        let newest = reports.values.reduce(AccountUsage()) { $0.merged(with: $1) }
        var usage = newest
        for (process, report) in reports {
            let fiveHours = Self.isSameValue(report.fiveHours, newest.fiveHours, now: now)
            let week = Self.isSameValue(report.week, newest.week, now: now)
            guard fiveHours || week, let record = records[process],
                  let response = await lastResponse(of: process, record: record)
            else {
                continue
            }
            usage.fiveHours = fiveHours ? usage.fiveHours?.seen(at: response) : usage.fiveHours
            usage.week = week ? usage.week?.seen(at: response) : usage.week
        }
        return usage
    }

    /// When the session that wrote `record` last got an API response; `nil` when its files are not found. A process
    /// that started after the record was written only has the same pid: nothing of it is read.
    private func lastResponse(of process: Int32, record: UsageRecord) async -> Date? {
        let known = responses[process]?.date
        let written = [record.fiveHour?.seenAt, record.sevenDay?.seenAt].compactMap(\.self).max() ?? 0
        guard let startedAt = processStart(process), startedAt.timeIntervalSince1970 <= written else {
            return known
        }
        let identity = AgentProcessIdentity(pid: process, startedAt: startedAt, kind: .claude)
        guard let found = await sessions.claudeLastResponse(of: identity) else {
            return known
        }
        let date = max(found, known ?? found)
        responses[process] = Response(record: record, date: date)
        return date
    }

    /// Whether `report` says the value shown, of a window that still runs.
    private static func isSameValue(_ report: UsageWindow?, _ shown: UsageWindow?, now: Date) -> Bool {
        guard let report, let shown, shown.resetsAt > now else {
            return false
        }
        return report.usedPercent == shown.usedPercent && report.resetsAt == shown.resetsAt
    }

    private static func window(_ window: UsageRecord.Window) -> UsageWindow {
        UsageWindow(
            usedPercent: window.usedPercent, resetsAt: Date(timeIntervalSince1970: window.resetsAt),
            seenAt: Date(timeIntervalSince1970: window.seenAt)
        )
    }
}
