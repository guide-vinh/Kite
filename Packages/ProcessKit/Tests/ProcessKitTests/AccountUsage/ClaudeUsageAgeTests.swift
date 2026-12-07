@testable import ClaudeStatusLine
import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// How old Claude Code's usage is: as old as the last API response of a session that reports the value shown. A status
/// line that runs again without a response changes nothing, and which value is shown stays the newest change.
struct ClaudeUsageAgeTests {
    private static let start = AgentSessionSandbox.processStart
    private static let minute: TimeInterval = 60
    /// Longer than the menu bar lets a value go unconfirmed (30 minutes).
    private static let later = start + 50 * minute

    /// Claude Code sessions with fake files: the pid record, the transcript and the recorder's runs.
    private struct Sessions {
        let sandbox: AgentSessionSandbox
        let records: URL

        init() throws {
            sandbox = try AgentSessionSandbox()
            records = try sandbox.root.makeDirectory("records")
        }

        func reader(
            at now: Date = later, processStart: @escaping @Sendable (Int32) -> Date? = { _ in start }
        ) -> AccountUsageReader {
            AccountUsageReader(records: records, sessions: sandbox.reader(), processStart: processStart) { now }
        }

        /// One run of the status line.
        func statusLine(_ process: Int32, _ fiveHours: Double, at time: Date, resetsIn: TimeInterval = 4 * 3600) {
            let limits = StatusLineInput.RateLimits(
                fiveHour: StatusLineLimit(
                    usedPercentage: fiveHours, resetsAt: start.timeIntervalSince1970 + resetsIn
                ),
                sevenDay: StatusLineLimit(usedPercentage: 38, resetsAt: start.timeIntervalSince1970 + 400_000)
            )
            UsageRecordFolder(url: records).record(limits, process: process, now: time)
        }

        /// The session's files with API responses at `responses`, then the `extra` transcript lines.
        func transcript(_ process: Int32, responses: [Date], extra: [String] = []) throws {
            let id = Self.sessionID(process)
            let pid = """
            {"sessionId":"\(id)","cwd":"/Volumes/Work/sample-app","startedAt":\(Int(start.timeIntervalSince1970) * 1000)}
            """
            try write(pid, to: "sessions/\(process).json")
            let lines = responses.map { Self.line("assistant", at: $0, message: Self.response) } + extra
            try write(lines.joined(separator: "\n") + "\n", to: "projects/-Volumes-Work-sample-app/\(id).jsonl")
        }

        func endSession(_ process: Int32) throws {
            try FileManager.default.removeItem(at: sandbox.claude.appending(path: "sessions/\(process).json"))
        }

        static let response = #"{"model":"claude-opus-5-5","content":[],"usage":{"input_tokens":8}}"#

        static func line(_ type: String, at time: Date, message: String, more: String = "") -> String {
            #"{"type":"\#(type)","timestamp":"\#(time.formatted(.iso8601))",\#(more)"message":\#(message)}"#
        }

        private static func sessionID(_ process: Int32) -> String {
            "0b6f2c1e-4a1d-4c3e-9a51-\(process)"
        }

        private func write(_ text: String, to path: String) throws {
            let file = sandbox.claude.appending(path: path)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try Data(text.utf8).write(to: file)
        }
    }

    @Test func aWorkingSessionKeepsAnUnchangedValueCurrent() async throws {
        let sessions = try Sessions()
        defer { sessions.sandbox.root.remove() }
        let last = Self.later - Self.minute
        sessions.statusLine(1, 62, at: Self.start + 60)
        sessions.statusLine(1, 62, at: last)
        try sessions.transcript(1, responses: [Self.start + 60, last])
        let usage = try #require(await sessions.reader().usage()[.claude])
        #expect(usage.fiveHours?.usedPercent == 62)
        #expect(usage.fiveHours?.seenAt == last)
        #expect(usage.week?.seenAt == last)
    }

    /// `refreshInterval` runs the status line of an idle session again and again: no response, so the value ages. A
    /// prompt, a tool result and a failed request are no responses either.
    @Test func anIdleSessionsTimerDoesNotKeepItsValueCurrent() async throws {
        let sessions = try Sessions()
        defer { sessions.sandbox.root.remove() }
        let response = Self.start + 60
        for run in 0 ..< 49 {
            sessions.statusLine(1, 62, at: response + Double(run) * Self.minute)
        }
        let recent = Self.later - Self.minute
        try sessions.transcript(1, responses: [response], extra: [
            Sessions.line("user", at: recent, message: #"{"content":"again"}"#),
            Sessions.line("assistant", at: recent, message: Sessions.response, more: #""isApiErrorMessage":true,"#),
            Sessions.line("assistant", at: recent, message: #"{"model":"<synthetic>","usage":{"input_tokens":0}}"#),
        ])
        let usage = try #require(await sessions.reader().usage()[.claude])
        #expect(usage.fiveHours?.seenAt == response)
        #expect(usage.week?.seenAt == response)
    }

    /// Session 1 reported 62 % and idles on its timer; session 2 reported 70 % after it. Also when session 1's last
    /// transcript entry is the newer one: a long response is written down after another session's report.
    @Test(arguments: [60, 49 * 60])
    func anotherSessionsOldValueNeverReplacesANewerOne(lastResponse: TimeInterval) async throws {
        let sessions = try Sessions()
        defer { sessions.sandbox.root.remove() }
        let newer = Self.start + 10 * Self.minute
        sessions.statusLine(1, 62, at: Self.start + 60)
        sessions.statusLine(2, 70, at: newer)
        sessions.statusLine(1, 62, at: Self.later)
        try sessions.transcript(1, responses: [Self.start + lastResponse])
        try sessions.transcript(2, responses: [newer])
        let usage = try #require(await sessions.reader().usage()[.claude])
        #expect(usage.fiveHours?.usedPercent == 70)
        #expect(usage.fiveHours?.seenAt == newer, "62 % says nothing about the age of 70 %")
    }

    /// Two sessions report the same value; the one that reported it first still works.
    @Test func anySessionWithTheSameValueKeepsItCurrent() async throws {
        let sessions = try Sessions()
        defer { sessions.sandbox.root.remove() }
        let last = Self.later - Self.minute
        sessions.statusLine(1, 62, at: Self.start + 60)
        sessions.statusLine(2, 62, at: Self.start + 120)
        try sessions.transcript(1, responses: [last])
        try sessions.transcript(2, responses: [Self.start + 120])
        #expect(await sessions.reader().usage()[.claude]?.fiveHours?.seenAt == last)
    }

    @Test func theAgeStaysWhenTheSessionEnds() async throws {
        let sessions = try Sessions()
        defer { sessions.sandbox.root.remove() }
        let last = Self.later - Self.minute
        sessions.statusLine(1, 62, at: Self.start + 60)
        try sessions.transcript(1, responses: [last])
        let reader = sessions.reader()
        #expect(await reader.usage()[.claude]?.fiveHours?.seenAt == last)
        try sessions.endSession(1)
        #expect(await reader.usage()[.claude]?.fiveHours?.seenAt == last)
        #expect(
            await sessions.reader().usage()[.claude]?.fiveHours?.seenAt == Self.start + 60,
            "without the session's files, the time of the change"
        )
    }

    /// A process that started after the record was written has only the pid in common with the session.
    @Test func aReusedPidSaysNothing() async throws {
        let sessions = try Sessions()
        defer { sessions.sandbox.root.remove() }
        let written = Self.start - 600
        sessions.statusLine(1, 62, at: written)
        try sessions.transcript(1, responses: [Self.later - Self.minute])
        #expect(await sessions.reader().usage()[.claude]?.fiveHours?.seenAt == written)
        #expect(await sessions.reader { _ in nil }.usage()[.claude]?.fiveHours?.seenAt == written)
    }

    @Test func aWindowThatIsOverIsNotConfirmed() async throws {
        let sessions = try Sessions()
        defer { sessions.sandbox.root.remove() }
        sessions.statusLine(1, 62, at: Self.start + 60, resetsIn: 40 * Self.minute)
        try sessions.transcript(1, responses: [Self.later - Self.minute])
        let usage = try #require(await sessions.reader().usage()[.claude])
        #expect(usage.fiveHours?.seenAt == Self.start + 60)
        #expect(usage.week?.seenAt == Self.later - Self.minute)
    }

    @Test func aProcessStartIsReadFromTheSystem() throws {
        let info = try #require(ProcessBSDInfo(pid: getpid()))
        #expect(info.owner == getuid())
        #expect(info.startedAt < Date())
        #expect(ProcessBSDInfo(pid: 0) == nil)
    }
}
