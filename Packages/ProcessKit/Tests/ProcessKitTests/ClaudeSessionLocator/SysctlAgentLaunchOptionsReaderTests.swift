import CoreKit
import Darwin
import Foundation
@testable import ProcessKit
import Testing

/// RCRESUME: the live `KERN_PROCARGS2` read of a child this test starts (never another process): the system `bash`
/// waiting on its own `read` builtin, with Claude Code's options as its extra arguments. Only the recorded child is
/// terminated.
@Suite(.serialized)
struct SysctlAgentLaunchOptionsReaderTests {
    private static let waitScript = "read line"
    private static let bash = "/bin/bash"

    /// Starts `bash -c 'read line' claude <words…>`, runs `body` with its identity, then terminates that child.
    private static func withChild(
        _ words: [String], kind: AgentToolKind = .claude, _ body: (AgentProcessIdentity) async throws -> Void
    ) async throws {
        let child = Process()
        child.executableURL = URL(filePath: bash)
        child.arguments = ["-c", waitScript, "claude"] + words
        child.environment = ["LC_ALL": "C"]
        let input = Pipe()
        child.standardInput = input
        try child.run()
        defer {
            child.terminate()
            child.waitUntilExit()
        }
        let started = try #require(ProcessBSDInfo(pid: child.processIdentifier)?.startedAt)
        try await body(AgentProcessIdentity(pid: child.processIdentifier, startedAt: started, kind: kind))
    }

    @Test(.enabled(if: FileManager.default.isExecutableFile(atPath: bash), "needs /bin/bash"))
    func readsRemoteControlAndTheFoldersOfTheChild() async throws {
        let log = RecordingFactsLog()
        let folder = URL(filePath: "/Volumes/Invented", directoryHint: .isDirectory)
        try await Self.withChild(["--remote-control", "Dự án hub", "--add-dir", "/tmp/a b", "sub"]) { process in
            let options = await SysctlAgentLaunchOptionsReader(log: log)
                .launchOptions(of: process, workingDirectory: folder)
            #expect(options?.remoteControl == true)
            #expect(options?.remoteControlName == "Dự án hub")
            #expect(options?.additionalDirectories.map { $0.path(percentEncoded: false) }
                == ["/tmp/a b/", "/Volumes/Invented/sub/"])
        }
        #expect(log.events.isEmpty)
    }

    @Test(.enabled(if: FileManager.default.isExecutableFile(atPath: bash), "needs /bin/bash"))
    func anotherStartTimeOrACodexProcessIsNotRead() async throws {
        let log = RecordingFactsLog()
        try await Self.withChild(["--remote-control"]) { process in
            let reused = AgentProcessIdentity(
                pid: process.pid, startedAt: process.startedAt.addingTimeInterval(-3600), kind: .claude
            )
            let reader = SysctlAgentLaunchOptionsReader(log: log)
            #expect(await reader.launchOptions(of: reused, workingDirectory: nil) == nil)
            let codex = AgentProcessIdentity(pid: process.pid, startedAt: process.startedAt, kind: .codex)
            #expect(await reader.launchOptions(of: codex, workingDirectory: nil) == nil)
        }
        #expect(log.events.count == 1) // The reused pid only: a Codex process is never read.
    }
}
