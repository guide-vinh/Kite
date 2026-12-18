import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// RCRESUME2: the locator answers Remote Control from the process's own pid file, read again on each call, in a temp
/// sandbox whose home folder is the sandbox root (never the real `~/.claude`); a missing file is `nil`, logged once by
/// name, and the launch options reader forwards it.
struct ClaudeSessionLocatorRemoteControlTests {
    private static func install(_ fixture: String, in folder: URL) throws {
        let file = folder.appending(path: "sessions").appending(path: "\(AgentSessionSandbox.pid).json")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(contentsOf: AgentSessionSandbox.fixture(fixture)).write(to: file)
    }

    @Test func theFileSaysOnWithItsNameAndIsReadAgain() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try Self.install("pid-idle.json", in: sandbox.claude)
        let locator = sandbox.locator()
        let process = AgentSessionSandbox.claudeProcess()
        let before = try #require(await locator.sessionRemoteControl(of: process))
        #expect(!before.isOn, "started without Remote Control")
        try Self.install("pid-remote-control.json", in: sandbox.claude)
        #expect(
            await locator.sessionRemoteControl(of: process)
                == AgentSessionRemoteControl(isOn: true, name: "Sample hub"),
            "turned on inside the session"
        )
    }

    @Test func aMissingOrJunkFileIsNilAndLoggedOnceByName() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let log = RecordingFactsLog()
        let locator = sandbox.locator(log: log)
        #expect(await locator.sessionRemoteControl(of: AgentSessionSandbox.claudeProcess()) == nil)
        #expect(log.events == [.failed(.claudePidFile, .missing)])
        try Self.install("pid-corrupt.json", in: sandbox.claude)
        #expect(await locator.sessionRemoteControl(of: AgentSessionSandbox.claudeProcess()) == nil)
        #expect(log.events.last == .failed(.claudePidFile, .malformed))
    }

    @Test func codexIsNeverAsked() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try Self.install("pid-remote-control.json", in: sandbox.claude)
        let log = RecordingFactsLog()
        #expect(await sandbox.locator(log: log).sessionRemoteControl(of: AgentSessionSandbox.codexProcess()) == nil)
        #expect(log.events.isEmpty)
    }

    @Test func theLaunchOptionsReaderForwardsTheFile() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try Self.install("pid-remote-control.json", in: sandbox.claude)
        let reader = SysctlAgentLaunchOptionsReader(log: RecordingFactsLog(), sessionFiles: sandbox.locator())
        #expect(await reader.sessionRemoteControl(of: AgentSessionSandbox.claudeProcess())
            == AgentSessionRemoteControl(isOn: true, name: "Sample hub"))
        let noFiles = SysctlAgentLaunchOptionsReader(log: RecordingFactsLog())
        #expect(await noFiles.sessionRemoteControl(of: AgentSessionSandbox.claudeProcess()) == nil)
    }
}
