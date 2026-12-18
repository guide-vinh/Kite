import ApplicationServices
import Darwin
import Foundation
import LiveCheckCore

/// AR.relaunch / UW.wait (AUTORESUME, UPDATEWAIT): the copy runs with the fixture shell (`UpdateRelaunchFixture`: only
/// the stubs and the system folders on PATH, `CLAUDE_CONFIG_DIR` in the fixture), stubs get Claude pid files, the
/// update relaunch goes through the copy's `updateRelaunch` hook command, and the copy's build is bumped as an
/// installed update bumps it. Only the agent folder, the copy and the copy's own preferences domain are touched.
@MainActor
struct UpdateRelaunchDriver {
    let t43: T43Driver
    let stubs: L2StubDriver

    init(context: CheckContext) {
        t43 = T43Driver(context: context)
        stubs = L2StubDriver(context: context, terminal: t43.terminal)
    }

    var context: CheckContext {
        t43.context
    }

    var workspace: V1Workspace {
        t43.workspace
    }

    var fixture: UpdateRelaunchFixture {
        UpdateRelaunchFixture(layout: stubs.layout)
    }

    /// Writes the fixture shell's startup files and the Claude config folder, then launches the copy with them.
    func relaunchWithFixtureShell() async throws {
        try FixtureShellWriter(paths: context.paths).write()
        try await context.relaunch(environment: fixture.launchEnvironment)
    }

    /// What `claude` resolves to in the shown tab (the fixture PATH: the stub, never the real tool).
    func resolvedClaude() async throws -> String? {
        try await workspace.run(AgentStubCommand.whichLine)
        var paths: [String] = []
        _ = try await workspace.waitForText { text in
            paths = AgentStubCommand.resolvedPaths(in: text)
            return !paths.isEmpty
        }
        return paths.first
    }

    /// Starts the claude stub `name` in the shown tab and writes its Claude pid file naming `sessionID`.
    /// RCRESUME2: `remoteControlName` writes the pid file as Claude Code does after `/remote-control` in the session.
    func startStub(
        _ name: String, sessionID: String, cwd: URL, extra: [String] = [], remoteControlName: String? = nil
    ) async throws {
        try await stubs.start(.claude, name: name, extra: extra)
        let tree = try await workspace.processTree()
        guard let row = tree.descendants(of: context.pid).first(where: {
            AgentStubCommand.isStubRow($0.arguments, kind: .claude, name: name, layout: stubs.layout)
        }), let started = Self.startTime(of: row.pid) else {
            throw V1CheckError.notFound("the claude stub \(name)'s process and start time")
        }
        let record = try UpdateRelaunchFixture.pidRecord(
            sessionID: sessionID, cwd: cwd.path, startedAt: started, remoteControlName: remoteControlName
        )
        try record.write(to: fixture.sessionsFolder.appending(path: "\(row.pid).json"), options: .atomic)
        context.log("stub \(name) pid \(row.pid): Claude pid file with session \(sessionID)")
    }

    /// Removes the quit cue a previous check's cleanup left for the resumed stubs (they run under the default name
    /// `session`): a stale cue ends a resumed stub at once (AR.sparkle after AR.relaunch, 2026-12-05 run 1).
    func clearResumedStubCue() throws {
        let cue = stubs.layout.cueFile(name: Self.resumedStubName)
        if FileManager.default.fileExists(atPath: cue.path) {
            try FileManager.default.removeItem(at: cue)
            context.log("removed a stale quit cue of the resumed stubs")
        }
    }

    /// The name the claude stub runs under when Kite resumes it (`claude --resume <id>`, no `--name`).
    static let resumedStubName = "session"

    /// The session ids the claude stubs under the copy were resumed with (`--resume <id>`), in pid order.
    func resumedSessionIDs() async throws -> [String] {
        try await resumedRows().map(\.id)
    }

    /// The resumed claude stubs' session ids with their whole argument lines (RCRESUME), in pid order.
    func resumedRows() async throws -> [(id: String, arguments: String)] {
        try await workspace.processTree().descendants(of: context.pid).sorted { $0.pid < $1.pid }
            .compactMap { row in fixture.resumedSessionID(arguments: row.arguments).map { ($0, row.arguments) } }
    }

    /// The copy's stored value of `key` (JSON text), or nil.
    func pref(_ key: String) async throws -> String? {
        try await t43.terminal.prefs().values[key]
    }

    /// Sends the update relaunch; returns the copy's answer.
    func sendUpdateRelaunch() async throws -> HookReply {
        try await context.gate.sendUpdateRelaunch()
    }

    /// Waits until the copy has quit, answering Terminate whenever the quit question shows, through the copy's hook
    /// (AXPress on a sheet's button fails while the copy is inactive).
    func waitForQuit(timeout: Duration) async throws -> Bool {
        var lastNote = ""
        return try await Waiter.until(timeout: timeout) {
            let note = workspace.app.windows.map { window in
                let sheets = window.children.filter { $0.role == "AXSheet" }.count
                return "\(window.title ?? "?") (\(window.subrole ?? "-"), sheets \(sheets))"
            }.joined(separator: "; ")
            if note != lastNote {
                context.log("waiting for the quit: windows \(note)")
                lastNote = note
            }
            if context.copyIsAlive, workspace.terminateButton != nil {
                if context.gate.mode == .background {
                    context.log("Terminate / Cancel question shown; Terminate (the copy's hook)")
                    try await context.gate.pressSheetButton(V1Labels.terminate)
                } else if let button = workspace.terminateButton {
                    context.log("Terminate / Cancel question shown; Terminate (AXPress, the copy is active)")
                    do {
                        try context.gate.press(button)
                    } catch let InputGateError.accessibilityFailed(_, code) where code == -25205 || code == -25204 {
                        // The copy quits while it answers the press (hosted run 47575512419): the loop sees it gone.
                        context.log("AXPress on Terminate answered \(code); the copy may be quitting")
                    }
                }
                try await Waiter.pause(Timing.updateQuestionAnswerGap)
            }
            return !context.copyIsAlive
        }
    }

    /// The copy's `CFBundleVersion`.
    func build() async throws -> String {
        let result = try await context.tools.shell.checked(
            context.tools.tool("plutil"), ["-extract", "CFBundleVersion", "raw", context.paths.copyInfoPlist.path]
        )
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Writes `build` as the copy's `CFBundleVersion` and signs the copy again (ad hoc, as `CopyPreparer` does), while
    /// the copy is not running.
    func setBuild(_ build: String) async throws {
        guard !context.copyIsAlive, context.paths.isInsideAgentFolder(context.paths.copyApp) else {
            throw HarnessError.safetyRefusal("the copy must be quit, inside the agent folder, to change its build")
        }
        let plist = context.paths.copyInfoPlist.path
        _ = try await context.tools.shell.checked(
            context.tools.tool("plutil"), ["-replace", "CFBundleVersion", "-string", build, plist]
        )
        _ = try await context.tools.shell.checked(
            context.tools.tool("codesign"), ["-f", "-s", "-", context.paths.copyApp.path]
        )
        context.log("copy build set to \(build) and signed again (ad hoc)")
    }

    /// The update question's sheet in any copy window: its texts, or nil when none shows.
    func updateQuestionTexts() -> [String]? {
        for window in workspace.app.windows
            where TerminalAX.button(UpdateRelaunchLabels.whenTheyFinish, under: window) != nil
        {
            return TerminalAX.texts(under: window)
        }
        return nil
    }

    /// Answers the update question with Return (its default button, Update When They Finish) or Escape (Later),
    /// through the copy's hook (AXPress on a sheet's button fails while the copy is inactive).
    func answerUpdateQuestion(_ key: KeyStroke) async throws {
        context.log("update question: \(key)")
        try await context.gate.send(key)
    }

    /// Saves `text` next to the run's results as `<check id>-<name>` (logged, never thrown).
    func writeEvidence(_ name: String, text: String) {
        let url = context.evidence.folder.appending(path: "\(context.currentCheckID)-\(name)")
        do {
            try Data(text.utf8).write(to: url, options: .atomic)
            context.log("evidence \(url.lastPathComponent)")
        } catch {
            context.log("evidence \(name): \(error.localizedDescription)")
        }
    }

    /// When `pid` started (libproc), or nil.
    static func startTime(of pid: Int32) -> Date? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else {
            return nil
        }
        return Date(timeIntervalSince1970: TimeInterval(info.pbi_start_tvsec)
            + TimeInterval(info.pbi_start_tvusec) / microsecondsPerSecond)
    }

    private static let microsecondsPerSecond: TimeInterval = 1_000_000
}

/// The English texts the update-relaunch checks look for.
enum UpdateRelaunchLabels {
    static let whenTheyFinish = "Update When They Finish"
    static let now = "Update Now"
    static let later = "Later"
    static let oneTerminalTitle = "1 terminal is still running a command"
    static let heldReply = "relaunch held by the app"
    static let markerKey = "updates.relaunchMarker"
    static let openTabsKey = "terminal.openTabs"
}
