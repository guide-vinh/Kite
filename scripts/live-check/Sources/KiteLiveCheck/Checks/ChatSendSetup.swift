import Darwin
import Foundation
import LiveCheckCore

/// LF.chatsend's setup and cleanup (CHATSEND): the fixture Claude Code folder (`ChatSendFixture`) as the copy's
/// `chat.claudeConfigFolderOverride`, a relaunch so the copy reads it, p1 with a Kite terminal, the claude stub started
/// there by its path with its paste cue, and the stub's pid record and transcript written into the fixture folder. The
/// record's `startedAt` is the stub process's own start (libproc), which Kite checks against the process.
@MainActor
struct ChatSendSetup {
    let context: CheckContext
    let workspace: V1Workspace

    var root: URL {
        context.fixture(ChatSendFixture.folder).standardizedFileURL
    }

    var config: URL {
        root.appendingPathComponent(ChatSendFixture.configFolder, isDirectory: true)
    }

    var layout: AgentStubLayout {
        AgentStubLayout(paths: context.paths)
    }

    private var project: URL {
        context.fixture("projects/\(ChatSendFixture.project)").standardizedFileURL
    }

    /// Writes the empty config folder and the preference, relaunches the copy and opens p1 with a Kite terminal.
    func prepare() async throws {
        guard context.paths.isInsideAgentFolder(root) else {
            throw HarnessError.safetyRefusal("fixture folder \(root.path) is outside the agent folder")
        }
        if FileManager.default.fileExists(atPath: root.path) {
            try FileManager.default.removeItem(at: root)
        }
        for folder in ["sessions", "projects/\(ChatSendFixture.transcriptFolder)"] {
            try FileManager.default.createDirectory(
                at: config.appendingPathComponent(folder, isDirectory: true), withIntermediateDirectories: true
            )
        }
        let value = try ChatSendFixture.configOverrideValue(path: config.path)
        try await defaults(DefaultsEntry(key: ChatSendFixture.configOverrideKey, value: .data(value))
            .writeArguments(domain: context.identity.bundleID))
        try await workspace.useKiteEngine()
        try await context.relaunch()
        try await workspace.openKiteProjects([ChatSendFixture.project])
    }

    /// Starts the stub in p1's terminal, turns its paste cue on and returns its pid (the interpreter's process).
    func startStub() async throws -> Int32 {
        let cue = layout.cueFile(name: ChatSendFixture.project)
        if FileManager.default.fileExists(atPath: cue.path) {
            try FileManager.default.removeItem(at: cue) // An earlier quit cue would end the new stub at once.
        }
        try await workspace.run(V1ClaudeCheck.stubLine(context, project: ChatSendFixture.project))
        var pid: Int32?
        _ = try await Waiter.until(timeout: Timing.liveFreeChatWait) {
            pid = try await stubPID()
            return pid != nil
        }
        guard let pid else { throw V1CheckError.timedOut("the claude stub running under the copy") }
        try Data(AgentStubCue.paste.fileText(sequence: 1).utf8).write(to: cue, options: .atomic)
        guard try await workspace.waitForText(timeout: Timing.liveFreeChatWait, {
            $0.contains(AgentStubScript.pasteModeLine)
        }) else { throw V1CheckError.timedOut("the stub's paste cue (bracketed paste on)") }
        context.log("stub runs as pid \(pid); paste cue acted")
        return pid
    }

    /// The stub's pid record with `status` (Kite's facts poll reads it again within its interval).
    func writeSession(pid: Int32, status: ChatSendFixture.Status) throws {
        guard let started = Self.startTime(of: pid) else {
            throw V1CheckError.notFound("the start time of the stub process \(pid)")
        }
        let data = try ChatSendFixture.pidRecord(
            pid: pid, startedAt: started, cwd: project.path, status: status
        )
        try write(data, to: ChatSendFixture.pidPath(pid))
        context.log("pid record: \(status)")
    }

    func writeTranscript(sent: Bool) throws {
        try write(ChatSendFixture.transcript(sent: sent), to: ChatSendFixture.transcriptPath())
    }

    /// Writes a file under the config folder, making its folders first (the fixture folder may have been rebuilt).
    private func write(_ data: Data, to relativePath: String) throws {
        let file = config.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try data.write(to: file, options: .atomic)
    }

    /// Deletes the seeded preference, the cue file, the fixture folder and the copy's pasted-image folder; errors are
    /// logged, not thrown.
    func cleanUp() async {
        for key in ChatSendFixture.seededKeys {
            do {
                try await defaults(["delete", context.identity.bundleID, key])
            } catch {
                context.log("defaults delete \(key): \(error.localizedDescription)")
            }
        }
        let images = ChatSendFixture.imageFolder(
            bundleID: context.identity.bundleID, temporaryDirectory: FileManager.default.temporaryDirectory
        )
        for url in [layout.cueFile(name: ChatSendFixture.project), root, images]
            where FileManager.default.fileExists(atPath: url.path)
        {
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                context.log("cleanup \(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
    }

    /// Ends the stub by its quit cue (cleanup after a failure); logs, never throws.
    func quitStub() {
        do {
            let file = layout.cueFile(name: ChatSendFixture.project)
            try Data(AgentStubCue.quit.fileText(sequence: Limits.hubDashQuitSequence).utf8).write(to: file)
        } catch {
            context.log("quit cue: \(error.localizedDescription)")
        }
    }

    func stubPID() async throws -> Int32? {
        try await workspace.processTree().descendants(of: context.pid).first {
            AgentStubCommand.isStubRow($0.arguments, kind: .claude, name: ChatSendFixture.project, layout: layout)
        }?.pid
    }

    private func defaults(_ arguments: [String]) async throws {
        try CleanupPathPolicy(identity: context.identity).validate(context.identity.bundleID)
        let result = try await context.tools.shell.run(context.tools.tool("defaults"), arguments)
        context.log("defaults \(arguments.prefix(3).joined(separator: " ")): exit \(result.status)")
    }

    /// When `pid` started (`pbi_start_tvsec` + `pbi_start_tvusec`), as Kite reads it; `nil` when unreadable.
    static func startTime(of pid: Int32) -> Date? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard pid > 0, proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else {
            return nil
        }
        return Date(timeIntervalSince1970: TimeInterval(info.pbi_start_tvsec)
            + TimeInterval(info.pbi_start_tvusec) / microsecondsPerSecond)
    }

    private static let microsecondsPerSecond: TimeInterval = 1_000_000
}
