import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

/// The candidate chain of `ClaudeSessionLocator` (CHATVIEW, design §2), in a temp sandbox: the home folder is the
/// sandbox root, so `~/.claude` is never the real one.
struct ClaudeSessionLocatorTests {
    private static let otherSessionID = "7e1d0c2b-3a4f-4b5c-8d6e-9f0a1b2c3d4e"

    /// `<folder>/sessions/4242.json` from a pid fixture, its session id replaced when `sessionID` is given.
    private static func installPid(_ fixture: String, in folder: URL, sessionID: String? = nil) throws {
        let data = try Data(contentsOf: AgentSessionSandbox.fixture(fixture))
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        if let sessionID {
            object["sessionId"] = sessionID
        }
        let file = folder.appending(path: "sessions").appending(path: "\(AgentSessionSandbox.pid).json")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: object).write(to: file)
    }

    /// An empty transcript at `<folder>/projects/-Volumes-Work-sample-app/<sessionID>.jsonl`.
    @discardableResult
    private static func installTranscript(
        in folder: URL, sessionID: String = AgentSessionSandbox.sessionID
    ) throws -> URL {
        let file = folder.appending(path: "projects/-Volumes-Work-sample-app").appending(path: "\(sessionID).jsonl")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: file)
        return file
    }

    private static func match(_ folder: URL, _ id: String = AgentSessionSandbox.sessionID) -> ClaudeSessionMatch {
        ClaudeSessionMatch(configFolder: folder, sessionID: id, workingDirectory: AgentSessionSandbox.fixtureCwd)
    }

    @Test func theOverrideWins() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let override = try sandbox.root.makeDirectory("chosen")
        let perTab = try sandbox.root.makeDirectory("per-tab")
        for folder in [override, perTab, sandbox.claude] {
            try Self.installPid("pid-busy.json", in: folder)
        }
        let transcript = try Self.installTranscript(in: override)
        let location = await sandbox.locator(override: override, processFolder: perTab)
            .locate(AgentSessionSandbox.claudeProcess())
        #expect(location == .located(Self.match(override), transcript: transcript))
    }

    @Test func theProcessFolderWinsOverTheLoginShell() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let perTab = try sandbox.root.makeDirectory("per-tab")
        for folder in [perTab, sandbox.claude] {
            try Self.installPid("pid-busy.json", in: folder)
            try Self.installTranscript(in: folder)
        }
        let location = await sandbox.locator(processFolder: perTab).locate(AgentSessionSandbox.claudeProcess())
        guard case let .located(match, transcript) = location else {
            Issue.record("expected located, got \(location)")
            return
        }
        #expect(match.configFolder == perTab)
        #expect(transcript.path(percentEncoded: false).hasPrefix(perTab.path(percentEncoded: false)))
    }

    @Test func aRecordOfAnotherStartIsSkippedForTheNextFolder() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let override = try sandbox.root.makeDirectory("chosen")
        let perTab = try sandbox.root.makeDirectory("per-tab")
        try Self.installPid("pid-reused.json", in: override)
        try Self.installPid("pid-busy.json", in: perTab)
        let transcript = try Self.installTranscript(in: perTab)
        let location = await sandbox.locator(override: override, processFolder: perTab)
            .locate(AgentSessionSandbox.claudeProcess())
        #expect(location == .located(Self.match(perTab), transcript: transcript))
    }

    @Test func theHomeFolderIsTheLastCandidate() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let home = sandbox.root.url.appending(path: ".claude", directoryHint: .isDirectory)
        try Self.installPid("pid-busy.json", in: home)
        let location = await sandbox.locator().locate(AgentSessionSandbox.claudeProcess())
        #expect(location == .transcriptMissing(Self.match(home)))
    }

    @Test func nothingFoundListsEachFolderOnceInOrder() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let override = sandbox.root.url.appending(path: "chosen", directoryHint: .isDirectory)
        let sameAsLoginShell = URL(filePath: sandbox.claude.path(percentEncoded: false) + "/")
        let log = RecordingFactsLog()
        let location = await sandbox.locator(override: override, processFolder: sameAsLoginShell, log: log)
            .locate(AgentSessionSandbox.claudeProcess())
        let home = sandbox.root.url.appending(path: ".claude", directoryHint: .isDirectory)
        #expect(location == .notFound(foldersSearched: [override, sameAsLoginShell, home]))
        #expect(log.events == [.failed(.claudePidFile, .missing)])
    }

    @Test func aMatchWithoutItsTranscriptIsDistinct() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try Self.installPid("pid-idle.json", in: sandbox.claude)
        let log = RecordingFactsLog()
        let location = await sandbox.locator(log: log).locate(AgentSessionSandbox.claudeProcess())
        #expect(location == .transcriptMissing(Self.match(sandbox.claude)))
        // The projects folder is missing too, so the search logs it before the lookup does.
        #expect(!log.events.isEmpty && log.events.allSatisfy { $0 == .failed(.claudeTranscript, .missing) })
    }

    /// A link out of the config folder is never followed: neither a transcript that is one nor a project folder that
    /// is one. A config folder that is itself a link (kept with the user's dotfiles) still works.
    @Test func aTranscriptLinkedOutOfTheConfigFolderIsNotUsed() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try Self.installPid("pid-busy.json", in: sandbox.claude)
        let outside = try Self.installTranscript(in: sandbox.root.makeDirectory("outside"))
        let projects = sandbox.claude.appending(path: "projects/-Volumes-Work-sample-app", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: projects, withIntermediateDirectories: true)
        let manager = FileManager.default
        let link = projects.appending(path: "\(AgentSessionSandbox.sessionID).jsonl")
        try manager.createSymbolicLink(at: link, withDestinationURL: outside)
        #expect(await sandbox.locator().locate(AgentSessionSandbox.claudeProcess())
            == .transcriptMissing(Self.match(sandbox.claude)))
        try manager.removeItem(at: projects)
        try manager.createSymbolicLink(at: projects, withDestinationURL: outside.deletingLastPathComponent())
        let folderLog = RecordingFactsLog()
        #expect(await sandbox.locator(log: folderLog).locate(AgentSessionSandbox.claudeProcess())
            == .transcriptMissing(Self.match(sandbox.claude)))
        #expect(folderLog.events == [.failed(.claudeTranscript, .outsideConfigFolder)])
    }

    @Test func aConfigFolderThatIsALinkStillFindsItsTranscript() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let real = try sandbox.root.makeDirectory("dotfiles-claude")
        try Self.installPid("pid-busy.json", in: real)
        try Self.installTranscript(in: real)
        let linked = sandbox.root.url.appending(path: "linked-claude", directoryHint: .isDirectory)
        try FileManager.default.createSymbolicLink(at: linked, withDestinationURL: real)
        let location = await sandbox.locator(processFolder: linked).locate(AgentSessionSandbox.claudeProcess())
        guard case let .located(match, _) = location else {
            Issue.record("expected located, got \(location)")
            return
        }
        #expect(match.configFolder == linked)
    }

    @Test func aNewSessionIDInTheSameProcessIsSeen() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try Self.installPid("pid-busy.json", in: sandbox.claude)
        let first = try Self.installTranscript(in: sandbox.claude)
        let environment = FixedProcessEnvironment(folder: nil)
        let locator = sandbox.locator(environment: environment)
        #expect(await locator.locate(AgentSessionSandbox.claudeProcess()) == .located(
            Self.match(sandbox.claude), transcript: first
        ))
        try Self.installPid("pid-busy.json", in: sandbox.claude, sessionID: Self.otherSessionID)
        let second = try Self.installTranscript(in: sandbox.claude, sessionID: Self.otherSessionID)
        #expect(await locator.locate(AgentSessionSandbox.claudeProcess()) == .located(
            Self.match(sandbox.claude, Self.otherSessionID), transcript: second
        ))
        #expect(environment.reads == 1, "the process environment is read once per process")
    }

    @Test func aChangedOverrideAppliesAtTheNextCall() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let chosen = try sandbox.root.makeDirectory("chosen")
        try Self.installPid("pid-busy.json", in: chosen)
        let setting = OSAllocatedUnfairLock<URL?>(initialState: nil)
        let claude = sandbox.claude
        let locator = ClaudeSessionLocator(
            overrideFolder: { setting.withLock { $0 } }, loginShellFolder: { claude },
            homeDirectory: sandbox.root.url, environmentReader: FixedProcessEnvironment(folder: nil),
            fileReader: FileHandleAgentSessionFileReader(), log: RecordingFactsLog()
        )
        guard case .notFound = await locator.locate(AgentSessionSandbox.claudeProcess()) else {
            Issue.record("expected notFound before the override is set")
            return
        }
        setting.withLock { $0 = chosen }
        #expect(await locator.locate(AgentSessionSandbox.claudeProcess()) == .transcriptMissing(Self.match(chosen)))
    }

    @Test func theFactsReaderFollowsAPerTabFolder() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let perTab = try sandbox.root.makeDirectory("per-tab")
        try Self.installPid("pid-busy.json", in: perTab)
        let locator = sandbox.locator(processFolder: perTab)
        let reader = AgentSessionFactsReader(
            configDirectories: { [directories = sandbox.directories] in directories }, claudeLocator: locator,
            fileReader: FileHandleAgentSessionFileReader(), log: RecordingFactsLog(), calendar: Calendar.current
        )
        let facts = await reader.facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        #expect(facts?.status == .working)
        #expect(facts?.sessionID == AgentSessionSandbox.sessionID)
        #expect(await sandbox.reader().facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil) == nil)
    }
}
