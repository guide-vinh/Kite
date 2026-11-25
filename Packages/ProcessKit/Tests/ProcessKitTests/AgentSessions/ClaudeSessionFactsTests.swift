import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// The Claude Code side of `AgentSessionFactsReader` on fixture files (step 52): one fixture per state, the pid
/// guard, missing and corrupt files.
struct ClaudeSessionFactsTests {
    /// The working fixture's last usage: 12 + 3,400 + 120,000.
    private static let workingContext = 123_412
    private static let opusWindow = 1_000_000
    /// `pid-busy.json`'s `sessionId` (G4).
    private static let sessionID = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"

    private func facts(pid: String, transcript: String? = "claude-working.jsonl", catalog: Bool = true) async throws
        -> AgentSessionFacts?
    {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try sandbox.installPid(pid)
        if let transcript {
            try sandbox.installTranscript(transcript)
        }
        if catalog {
            try sandbox.installCatalog()
        }
        return await sandbox.reader().facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
    }

    @Test func workingSessionHasItsContextModelAndTool() async throws {
        let facts = try #require(try await facts(pid: "pid-busy.json"))
        #expect(facts.status == .working)
        #expect(facts.statusSince == Date(timeIntervalSince1970: 1_795_165_260))
        #expect(facts.model == "claude-opus-5-5")
        #expect(facts.context == AgentContextUsage(usedTokens: Self.workingContext, windowTokens: Self.opusWindow))
        #expect(facts.currentTool == "Bash")
        #expect(facts.lastActivity == AgentRecordedTime.date(fromISO8601: "2026-11-20T09:00:04.250Z"))
        #expect(facts.sessionID == Self.sessionID, "G4: the pid file's sessionId")
    }

    @Test func idleSessionHasNoOpenTool() async throws {
        let facts = try #require(try await facts(pid: "pid-idle.json", transcript: "claude-idle.jsonl"))
        #expect(facts.status == .idle)
        #expect(facts.currentTool == nil)
        #expect(facts.context?.usedTokens == 8 + 600 + 123_500)
        #expect(facts.lastActivity == AgentRecordedTime.date(fromISO8601: "2026-11-20T09:00:05.250Z"))
    }

    @Test func shellStatusIsIdle() async throws {
        #expect(try await facts(pid: "pid-shell.json")?.status == .idle)
    }

    @Test(arguments: [
        ("pid-waiting-permission.json", AgentWaitReason.permission),
        ("pid-waiting-input.json", .input),
        ("pid-waiting-dialog.json", .dialog),
        ("pid-waiting-other.json", .other),
    ])
    func waitingSessionNamesItsReason(pid: String, reason: AgentWaitReason) async throws {
        #expect(try await facts(pid: pid)?.status == .waiting(reason))
    }

    @Test func apiErrorWithNothingAfterItIsFailed() async throws {
        let facts = try #require(try await facts(pid: "pid-idle.json", transcript: "claude-failed.jsonl"))
        #expect(facts.status == .failed)
        #expect(facts.model == "claude-opus-5-5", "the synthetic error line is not the model")
    }

    @Test func aBusySessionAfterAnErrorIsStillWorking() async throws {
        #expect(try await facts(pid: "pid-busy.json", transcript: "claude-failed.jsonl")?.status == .working)
    }

    @Test func syntheticAndSidechainLinesAreSkipped() async throws {
        let facts = try #require(try await facts(pid: "pid-idle.json", transcript: "claude-synthetic-sidechain.jsonl"))
        #expect(facts.context?.usedTokens == 5 + 1000 + 50000)
        #expect(facts.model == "claude-opus-5-5")
    }

    @Test func aTruncatedLastLineIsSkipped() async throws {
        let facts = try #require(try await facts(pid: "pid-busy.json", transcript: "claude-truncated.jsonl"))
        #expect(facts.context?.usedTokens == 3003)
    }

    @Test func anUnknownModelHasTokensWithoutAWindow() async throws {
        let facts = try #require(try await facts(pid: "pid-idle.json", transcript: "claude-unknown-model.jsonl"))
        #expect(facts.model == "claude-novel-9")
        #expect(facts.context == AgentContextUsage(usedTokens: 4002, windowTokens: nil))
    }

    @Test func noCatalogMeansNoWindow() async throws {
        let facts = try #require(try await facts(pid: "pid-busy.json", catalog: false))
        #expect(facts.context == AgentContextUsage(usedTokens: Self.workingContext, windowTokens: nil))
    }

    /// G4: the session id comes from the pid file alone, so it is known without a transcript too.
    @Test func aMissingTranscriptKeepsThePidFacts() async throws {
        let facts = try #require(try await facts(pid: "pid-busy.json", transcript: nil))
        #expect(facts == AgentSessionFacts(
            status: .working, statusSince: Date(timeIntervalSince1970: 1_795_165_260), sessionID: Self.sessionID
        ))
    }

    @Test func aReusedPidHasNoFacts() async throws {
        #expect(try await facts(pid: "pid-reused.json") == nil)
    }

    @Test func aStartWithinTheToleranceMatches() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try sandbox.installPid("pid-busy.json")
        let late = AgentSessionSandbox.processStart.addingTimeInterval(AgentSessionFactsReader.startTolerance / 2)
        let facts = await sandbox.reader().facts(
            for: AgentSessionSandbox.claudeProcess(startedAt: late),
            workingDirectory: nil
        )
        #expect(facts?.status == .working)
    }

    @Test func aCorruptPidFileHasNoFacts() async throws {
        let log = RecordingFactsLog()
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try sandbox.installPid("pid-corrupt.json")
        let facts = await sandbox.reader(log: log).facts(
            for: AgentSessionSandbox.claudeProcess(),
            workingDirectory: nil
        )
        #expect(facts == nil)
        #expect(log.events == [.failed(.claudePidFile, .malformed)])
    }

    @Test func aMissingPidFileHasNoFacts() async throws {
        let log = RecordingFactsLog()
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let facts = await sandbox.reader(log: log).facts(
            for: AgentSessionSandbox.claudeProcess(),
            workingDirectory: nil
        )
        #expect(facts == nil)
        #expect(log.events == [.failed(.claudePidFile, .missing)])
    }
}
