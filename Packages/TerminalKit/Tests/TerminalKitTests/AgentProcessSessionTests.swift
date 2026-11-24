import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// `agentProcess()` of both engines on a real pty (step 52): a copy of the system `sleep` in a folder named `claude`
/// plays the agent (the rule reads only the resolved path), in an isolated temp HOME.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct AgentProcessSessionTests {
    /// The agent's start time read from libproc is at most this far from the test's own clock.
    private static let startTolerance: TimeInterval = 60
    private static let interrupt = "\u{3}"

    /// An executable named `name` on the system default PATH.
    private static func systemTool(_ name: String) throws -> URL {
        let tool = try TerminalTestSupport.systemDefaultPath().split(separator: ":")
            .map { URL(filePath: String($0), directoryHint: .isDirectory).appending(path: name) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }
        return try #require(tool)
    }

    /// `<directory>/claude/sleep`, a copy of the system `sleep`, signed ad hoc: a copied platform binary keeps a
    /// signature that is valid only at its system path, and the kernel kills the copy at launch.
    private static func fakeAgent(in directory: URL) throws -> URL {
        let folder = directory.appending(path: "claude", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let copy = folder.appending(path: "sleep")
        try FileManager.default.copyItem(at: systemTool("sleep"), to: copy)
        let signing = Process()
        signing.executableURL = try systemTool("codesign")
        signing.arguments = ["--sign", "-", "--force", copy.path(percentEncoded: false)]
        signing.standardOutput = FileHandle.nullDevice
        signing.standardError = FileHandle.nullDevice
        try signing.run()
        signing.waitUntilExit() // test setup off the app; the signing takes milliseconds
        try #require(signing.terminationStatus == 0)
        return copy
    }

    private static func waitForAgent(_ read: () async -> AgentProcessIdentity?) async throws -> AgentProcessIdentity? {
        for _ in 0 ..< TerminalTestSupport.pollLimit {
            if let agent = await read() {
                return agent
            }
            try await Task.sleep(for: TerminalTestSupport.pollInterval)
        }
        return await read()
    }

    @Test func kiteSessionNamesTheAgent() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let agentPath = try Self.fakeAgent(in: directory).path(percentEncoded: false)
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        #expect(await session.agentProcess() == nil) // not started
        try await KiteSessionTestSupport.startAndWait(session)
        #expect(await session.agentProcess() == nil) // the shell is in the foreground
        let launched = Date()
        KiteSessionTestSupport.type("\(agentPath) \(TerminalTestSupport.runningCommandSeconds)", into: session)
        let agent = try await #require(Self.waitForAgent { await session.agentProcess() })
        #expect(agent.kind == .claude)
        #expect(try agent.pid != (KiteSessionTestSupport.pid(of: session)))
        #expect(abs(agent.startedAt.timeIntervalSince(launched)) < Self.startTolerance)
        session.gridView.send(Array(Self.interrupt.utf8))
        #expect(try await KiteSessionTestSupport.waitForActivity(of: session) { $0 == .idle })
        #expect(await session.agentProcess() == nil)
    }

    @Test func swiftTermSessionNamesTheAgent() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let agentPath = try Self.fakeAgent(in: directory).path(percentEncoded: false)
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration)
        #expect(await session.agentProcess() == nil) // not started
        try session.start()
        defer { session.terminate() }
        let launched = Date()
        session.terminalView.send(txt: "\(agentPath) \(TerminalTestSupport.runningCommandSeconds)\n")
        let agent = try await #require(Self.waitForAgent { await session.agentProcess() })
        #expect(agent.kind == .claude)
        #expect(abs(agent.startedAt.timeIntervalSince(launched)) < Self.startTolerance)
        session.terminate()
        #expect(await session.agentProcess() == nil)
    }
}
