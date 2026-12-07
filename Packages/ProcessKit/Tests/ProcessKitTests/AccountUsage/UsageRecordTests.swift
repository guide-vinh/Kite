@testable import ClaudeStatusLine
import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// The stored usage: when a value counts as new, and many sessions writing at once.
struct UsageRecordTests {
    private static let start = Date(timeIntervalSince1970: 1_796_690_000)

    private static func limits(_ fiveHour: Double?, _ week: Double?, reset: Double = 1_796_700_000)
        -> StatusLineInput.RateLimits
    {
        StatusLineInput.RateLimits(
            fiveHour: fiveHour.map { StatusLineLimit(usedPercentage: $0, resetsAt: reset) },
            sevenDay: week.map { StatusLineLimit(usedPercentage: $0, resetsAt: 1_796_900_000) }
        )
    }

    /// An idle session's status line runs again on its refresh timer: its old value keeps its old time.
    @Test func anUnchangedValueKeepsItsTime() {
        let first = UsageRecord().updated(with: Self.limits(62, 38), now: Self.start)
        let again = first.updated(with: Self.limits(62, 38), now: Self.start.addingTimeInterval(3600))
        #expect(again == first)
        let grown = first.updated(with: Self.limits(63, 38), now: Self.start.addingTimeInterval(3600))
        #expect(grown.fiveHour?.seenAt == Self.start.timeIntervalSince1970 + 3600)
        #expect(grown.sevenDay == first.sevenDay)
        let nextWindow = first.updated(with: Self.limits(62, 38, reset: 1_796_718_000), now: Self.start + 1)
        #expect(nextWindow.fiveHour?.seenAt == Self.start.timeIntervalSince1970 + 1)
    }

    @Test func anAbsentWindowKeepsTheStoredOneAndValuesAreCutToTheRange() {
        let first = UsageRecord().updated(with: Self.limits(130, nil), now: Self.start)
        #expect(first.fiveHour?.usedPercent == 100)
        #expect(first.sevenDay == nil)
        #expect(first.updated(with: Self.limits(nil, nil), now: Self.start + 9) == first)
    }

    @Test func theNewestChangeOfAnySessionWins() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let records = try sandbox.root.makeDirectory("records")
        let folder = UsageRecordFolder(url: records)
        folder.record(Self.limits(62, 38), process: 1, now: Self.start)
        folder.record(Self.limits(70, 39), process: 2, now: Self.start + 60)
        folder.record(Self.limits(62, 38), process: 1, now: Self.start + 120) // The idle one's timer.
        let reader = AccountUsageReader(records: records, sessions: sandbox.reader())
        let usage = try #require(await reader.usage()[.claude])
        #expect(usage.fiveHours?.fraction == 0.7)
        #expect(usage.week?.fraction == 0.39)
        #expect(usage.week?.seenAt == Self.start + 60)
    }

    @Test func oldRecordsAndForeignFilesAreLeftOut() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let records = try sandbox.root.makeDirectory("records")
        let folder = UsageRecordFolder(url: records)
        folder.record(Self.limits(62, 38), process: 1, now: Self.start)
        try Data("{\"fiveHour\":".utf8).write(to: records.appending(path: "2.json"))
        #expect(folder.records().count == 1)
        let later = Date().addingTimeInterval(9 * 24 * 60 * 60)
        let reader = AccountUsageReader(
            records: records, sessions: sandbox.reader(), processStart: { _ in nil }, now: { later }
        )
        #expect(await reader.usage().isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: records.path).isEmpty)
    }

    /// A reader that opened the file before a write still reads the whole old record.
    @Test func aWriteReplacesTheFileInsteadOfChangingIt() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let folder = UsageRecordFolder(url: root.url)
        folder.record(Self.limits(62, 38), process: 1, now: Self.start)
        let open = try FileHandle(forReadingFrom: root.url.appending(path: "1.json"))
        folder.record(Self.limits(63, 38), process: 1, now: Self.start + 1)
        let old = try JSONDecoder().decode(UsageRecord.self, from: #require(try open.readToEnd()))
        #expect(old.fiveHour?.usedPercent == 62)
        #expect(folder.records()[1]?.fiveHour?.usedPercent == 63)
    }

    /// Real recorder processes of several sessions, and of one session at once; a reader never sees part of a record.
    @Test func manySessionsWriteAtOnce() async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        let folder = UsageRecordFolder(url: sandbox.records)
        let sessions = 12
        try await withThrowingTaskGroup(of: Void.self) { group in
            for session in 1 ... sessions {
                group.addTask {
                    let input = try sandbox.input(fiveHour: Double(session), week: Double(session))
                    // The inner shell is the session: the recorder's parent. Two runs at once, as after a cancel.
                    let line = StatusLineCommandText.quoted(sandbox.recording(nil))
                    let script = "json=$(cat); for run in 1 2; do printf %s \"$json\" | sh -c \(line) & done; wait"
                    _ = try await sandbox.run("sh -c \(StatusLineCommandText.quoted(script)); true", input: input)
                }
            }
            group.addTask {
                for _ in 0 ..< 200 {
                    let files = try FileManager.default.contentsOfDirectory(
                        at: sandbox.records, includingPropertiesForKeys: nil
                    ).filter { $0.pathExtension == "json" }
                    #expect(files.allSatisfy { UsageRecordFolder.read($0) != nil })
                    await Task.yield()
                }
            }
            try await group.waitForAll()
        }
        let values = Set(folder.records().values.compactMap(\.fiveHour?.usedPercent))
        #expect(values == Set((1 ... sessions).map(Double.init)))
        let names = try FileManager.default.contentsOfDirectory(atPath: sandbox.records.path)
        #expect(names.allSatisfy { !$0.hasSuffix(".tmp") }, "no temporary file is left")
    }
}
