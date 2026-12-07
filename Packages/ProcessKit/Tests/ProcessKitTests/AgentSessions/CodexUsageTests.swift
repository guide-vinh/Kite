import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// Codex's account usage from its rollouts: the newest report wins over several files, windows are told apart by their
/// length, and a file without one is passed over.
struct CodexUsageTests {
    private static let readAt = Date(timeIntervalSince1970: 1_795_170_000) // 2026-11-20 10:20 UTC.

    private static func event(at time: String, limits: String) -> String {
        """
        {"timestamp":"2026-11-20T\(time).000Z","type":"event_msg","payload":{"type":"token_count","info":null,\
        "rate_limits":\(limits)}}
        """
    }

    private static func limits(
        _ five: Double,
        _ week: Double,
        id: String = "\"codex\"",
        swapped: Bool = false
    ) -> String {
        let first = "{\"used_percent\":\(five),\"window_minutes\":300,\"resets_at\":1795180000}"
        let second = "{\"used_percent\":\(week),\"window_minutes\":10079,\"resets_at\":1795600000}"
        let marker = AgentSessionSandbox.marker
        return """
        {"limit_id":\(id),"plan_type":"\(marker)","primary":\(swapped ? second : first),\
        "secondary":\(swapped ? first : second)}
        """
    }

    private func usage(_ files: [(name: String, lines: [String], age: TimeInterval)]) async throws -> AccountUsage {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        for file in files {
            try sandbox.installRollout(lines: file.lines, named: file.name, modified: Self.readAt - file.age)
        }
        return await sandbox.reader().codexUsage(now: Self.readAt)
    }

    @Test func theNewestReportOfAnyFileWins() async throws {
        let usage = try await usage([
            ("rollout-a.jsonl", [Self.event(at: "09:00:00", limits: Self.limits(10, 20))], 4800),
            ("rollout-b.jsonl", [
                Self.event(at: "09:30:00", limits: Self.limits(24, 83)), Self.event(at: "09:31:00", limits: "null"),
            ], 2900),
            ("rollout-c.jsonl", [Self.event(at: "10:00:00", limits: "null"), "{broken"], 60),
        ])
        #expect(usage.fiveHours?.fraction == 0.24)
        #expect(usage.week?.fraction == 0.83)
        #expect(usage.week?.resetsAt == Date(timeIntervalSince1970: 1_795_600_000))
        #expect(usage.week?.seenAt == AgentRecordedTime.date(fromISO8601: "2026-11-20T09:30:00.000Z"))
    }

    /// Codex writes a report per response: the same percentage again is a new report, with the event's own time. The
    /// file's date says nothing (another event was written since).
    @Test func anUnchangedValueIsAsOldAsItsLastReport() async throws {
        let usage = try await usage([("rollout-a.jsonl", [
            Self.event(at: "09:00:00", limits: Self.limits(24, 83)),
            Self.event(at: "10:10:00", limits: Self.limits(24, 83)),
            Self.event(at: "10:19:00", limits: "null"),
        ], 60)])
        let last = AgentRecordedTime.date(fromISO8601: "2026-11-20T10:10:00.000Z")
        #expect(usage.fiveHours?.seenAt == last)
        #expect(usage.week?.seenAt == last)
    }

    @Test func windowsAreToldApartByTheirLength() async throws {
        let usage = try await usage([
            ("rollout-a.jsonl", [Self.event(at: "09:00:00", limits: Self.limits(24, 83, swapped: true))], 60),
        ])
        #expect(usage.fiveHours?.fraction == 0.24)
        #expect(usage.week?.fraction == 0.83)
    }

    @Test func aModelsOwnLimitAndAWindowWithoutAResetTimeAreLeftOut() async throws {
        let noReset = "{\"primary\":{\"used_percent\":9,\"window_minutes\":299,\"resets_at\":null},\"secondary\":null}"
        let usage = try await usage([("rollout-a.jsonl", [
            Self.event(at: "09:00:00", limits: Self.limits(24, 83, id: "null")),
            Self.event(at: "09:01:00", limits: Self.limits(1, 1, id: "\"codex_other\"")),
            Self.event(at: "09:02:00", limits: noReset),
        ], 60)])
        #expect(usage.fiveHours?.fraction == 0.24)
    }

    @Test func noFilesAndNoReportsAreNoUsage() async throws {
        #expect(try await usage([]).isEmpty)
        #expect(try await usage([("rollout-a.jsonl", [Self.event(at: "09:00:00", limits: "null")], 60)]).isEmpty)
    }
}
