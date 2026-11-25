import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// The Codex side of `AgentSessionFactsReader` (step 52, D3): one matching rollout gives the facts; none or several
/// give nothing; Codex has no status.
struct CodexSessionFactsTests {
    private static let rolloutName = "rollout-2026-11-20T09-00-02-c0de2.jsonl"
    private static let otherName = "rollout-2026-11-20T09-00-30-c0de30.jsonl"

    private func facts(_ install: (AgentSessionSandbox, String) throws -> Void) async throws -> AgentSessionFacts? {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let workspace = try sandbox.root.makeDirectory("workspace")
        try install(sandbox, AgentSessionFactsReader.resolvedPath(workspace))
        return await sandbox.reader().facts(for: AgentSessionSandbox.codexProcess(), workingDirectory: workspace)
    }

    @Test func aSingleMatchGivesContextAndModel() async throws {
        let facts = try #require(try await facts { sandbox, cwd in
            try sandbox.installRollout("codex-rollout.jsonl", named: Self.rolloutName, cwd: cwd)
            try sandbox.installRollout("codex-rollout-elsewhere.jsonl", named: Self.otherName, cwd: cwd)
        })
        #expect(facts.status == nil)
        #expect(facts.model == "sample-codex-2")
        #expect(facts.context == AgentContextUsage(usedTokens: 41200, windowTokens: 258_400))
        #expect(facts.currentTool == nil)
        #expect(facts.lastActivity == AgentRecordedTime.date(fromISO8601: "2026-11-20T09:01:09.000Z"))
        #expect(facts.sessionID == "c0de2", "G4: the session_meta id")
    }

    @Test func twoMatchesAreAmbiguous() async throws {
        let facts = try await facts { sandbox, cwd in
            try sandbox.installRollout("codex-rollout.jsonl", named: Self.rolloutName, cwd: cwd)
            try sandbox.installRollout("codex-rollout-other.jsonl", named: Self.otherName, cwd: cwd)
        }
        #expect(facts == nil)
    }

    @Test func noMatchHasNoFacts() async throws {
        let facts = try await facts { sandbox, cwd in
            try sandbox.installRollout("codex-rollout-elsewhere.jsonl", named: Self.rolloutName, cwd: cwd)
        }
        #expect(facts == nil)
    }

    @Test func aSessionStartedBeforeTheProcessDoesNotMatch() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let workspace = try sandbox.root.makeDirectory("workspace")
        try sandbox.installRollout(
            "codex-rollout.jsonl", named: Self.rolloutName, cwd: AgentSessionFactsReader.resolvedPath(workspace)
        )
        let later = AgentProcessIdentity(
            pid: AgentSessionSandbox.pid, startedAt: AgentSessionSandbox.processStart.addingTimeInterval(60),
            kind: .codex
        )
        #expect(await sandbox.reader().facts(for: later, workingDirectory: workspace) == nil)
    }

    @Test func noWorkingDirectoryHasNoFacts() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        #expect(await sandbox.reader().facts(for: AgentSessionSandbox.codexProcess(), workingDirectory: nil) == nil)
    }

    @Test func theDayFoldersSurroundTheStart() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        let home = URL(filePath: "/codex-home", directoryHint: .isDirectory)
        let folders = CodexDayFolders.folders(
            codexHome: home,
            around: AgentSessionSandbox.processStart,
            calendar: calendar
        )
        let names = folders.map { $0.path(percentEncoded: false) }
        #expect(names.first == "/codex-home/sessions/2026/11/19/")
        #expect(names.contains("/codex-home/sessions/2026/11/20/"))
        #expect(names.last == "/codex-home/sessions/2026/11/23/")
        let span = ProcessKitLimits.codexDayFoldersBeforeStart + ProcessKitLimits.codexDayFoldersAfterStart + 1
        #expect(names.count == span)
    }

    /// G4: a `session_meta` id that is not a safe id (a space, a quote, empty) is dropped; the folder still reads.
    @Test(arguments: [("c0de2", "c0de2"), ("c0 de2", nil), ("c0de2'", nil), ("", nil)] as [(String, String?)])
    func onlyASafeSessionMetaIDIsKept(id: String, kept: String?) throws {
        let payload = #"{"id":"\#(id)","timestamp":"2026-11-20T09:00:02.000Z","cwd":"/w"}"#
        let line = #"{"type":"session_meta","payload":"# + payload + "}\n"
        let meta = try #require(CodexSessionMeta(head: Data(line.utf8)))
        #expect(meta.cwd == "/w")
        #expect(meta.id == kept)
    }
}
