import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// G4: `sessionID(for:workingDirectory:)` reads the id alone, from the pid file or the matching rollout's first line,
/// and never a transcript or rollout tail.
struct AgentSessionIDTests {
    @Test func claudeReadsOnlyThePidFile() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try sandbox.installPid("pid-busy.json")
        try sandbox.installTranscript("claude-working.jsonl")
        let counting = CountingFileReader()
        let id = await sandbox.reader(fileReader: counting)
            .sessionID(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        #expect(id == AgentSessionSandbox.sessionID)
        #expect(counting.tailReads == 0, "no transcript tail")
    }

    @Test func aReusedPidHasNoID() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try sandbox.installPid("pid-reused.json")
        let id = await sandbox.reader().sessionID(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        #expect(id == nil)
    }

    @Test func codexReadsOnlyTheMatchingRolloutsFirstLine() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let workspace = try sandbox.root.makeDirectory("workspace")
        try sandbox.installRollout(
            "codex-rollout.jsonl", named: "rollout-2026-11-20T09-00-02-c0de2.jsonl",
            cwd: AgentSessionFactsReader.resolvedPath(workspace)
        )
        let counting = CountingFileReader()
        let id = await sandbox.reader(fileReader: counting)
            .sessionID(for: AgentSessionSandbox.codexProcess(), workingDirectory: workspace)
        #expect(id == "c0de2")
        #expect(counting.tailReads == 0, "no rollout tail")
        #expect(counting.headReads == 1)
    }

    @Test func codexWithoutAFolderOrAMatchHasNoID() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let workspace = try sandbox.root.makeDirectory("workspace")
        let reader = sandbox.reader()
        #expect(await reader.sessionID(for: AgentSessionSandbox.codexProcess(), workingDirectory: nil) == nil)
        #expect(await reader.sessionID(for: AgentSessionSandbox.codexProcess(), workingDirectory: workspace) == nil)
    }
}
