import Foundation
import LiveCheckCore

/// V1.claude: in a Kite-engine terminal at the fixture root `projects/p1`, start `claude`: the harness's claude stub
/// (brief LC2-p1: never the real tool; `stubs/bin` is put on the tab's PATH and the stub is started by its path, so no
/// alias or PATH entry of the PO's can reach the real one). Pass: the interface (a folder-trust question or the main
/// screen, `V1ClaudeScreen`) shows in the terminal's AX text; then it is quit without any prompt (Escape on the trust
/// question, else ⌃C twice), no `claude` process is left under the copy (`ps`), and the shell prints a marker. Only the
/// recognised screen kind is recorded, never the screen text.
struct V1ClaudeCheck: Check {
    let id = "V1.claude"
    static let project = "p1"
    static let executable = "claude"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        do {
            try await workspace.openKiteProjects([Self.project])
            let outcome = try await drive(context, workspace)
            await workspace.endSession(stopping: [])
            return outcome
        } catch {
            await workspace.endSession(stopping: [Self.project])
            throw error
        }
    }

    @MainActor
    private func drive(_ context: CheckContext, _ workspace: V1Workspace) async throws -> CheckOutcome {
        try await workspace.run(Self.stubLine(context))
        _ = try await workspace.waitForText(timeout: Timing.claudeStartTimeout) {
            V1ClaudeScreen.classify($0) != .unknown
        }
        let screen = V1ClaudeScreen.classify(workspace.terminalText)
        let shot = await context.screenshot()
        context.log("claude screen: \(screen), screenshot \(shot.url?.lastPathComponent ?? "-")")
        if screen == .notFound {
            return .fail("the login shell did not find `claude` on its PATH")
        }
        let exited = try await Self.quitClaude(context, workspace, screen: screen) { try await workspace.interrupt() }
        guard exited else {
            return .fail("`claude` still runs under the copy after Escape/⌃C (screen seen: \(screen))")
        }
        guard screen.isClaudeInterface else {
            // Nothing more is typed: with an unrecognised screen a Return could reach a program still running.
            return .fail("Claude Code's interface was not recognised in the terminal text within "
                + "\(Timing.claudeStartTimeout); ⌃C sent, no claude process left")
        }
        let answers = try await workspace.shellAnswers(tag: "claude-done")
        let detail = "screen \(screen), quit with \(screen == .trustQuestion ? "Escape" : "⌃C ⌃C"), "
            + "no claude process under pid \(context.pid), shell marker \(answers ? "shown" : "missing")"
        return answers ? .pass(detail) : .fail("the shell did not answer after claude quit | \(detail)")
    }

    /// The line that starts the claude stub in a tab (export of `stubs/bin` and the stub's path; `--name <project>` as
    /// Kite names Claude sessions), checked by `AgentStubCommand.startsOnlyAStub`. Also used by 43.1.
    @MainActor
    static func stubLine(_ context: CheckContext, project: String = Self.project) throws -> String {
        let layout = AgentStubLayout(paths: context.paths)
        guard FileManager.default.isExecutableFile(atPath: layout.script(.claude).path),
              let line = AgentStubCommand.exportAndStart(.claude, name: project, layout: layout),
              AgentStubCommand.startsOnlyAStub(line, layout: layout)
        else { throw HarnessError.safetyRefusal("no usable claude stub at \(layout.script(.claude).path)") }
        return line
    }

    /// Escape on the trust question (its "exit" answer), else ⌃C twice; once more ⌃C twice if it still runs. Also used
    /// by 43.1, which passes its own `interrupt` (either engine) and project.
    @MainActor
    static func quitClaude(
        _ context: CheckContext,
        _ workspace: V1Workspace,
        screen: V1ClaudeScreen,
        project: String = Self.project,
        interrupt: () async throws -> Void
    ) async throws -> Bool {
        if screen == .trustQuestion {
            try await context.gate.send(KeyStroke(.escape))
        } else {
            try await interruptTwice(interrupt)
        }
        if try await waitForExit(context, workspace, project: project) {
            return true
        }
        context.log("claude still runs; ⌃C twice")
        try await interruptTwice(interrupt)
        return try await waitForExit(context, workspace, project: project)
    }

    @MainActor
    private static func interruptTwice(_ interrupt: () async throws -> Void) async throws {
        try await interrupt()
        try await Waiter.pause(Timing.claudeInterruptGap)
        try await interrupt()
    }

    /// No `claude` process below the copy and the tile no longer says "Claude running".
    @MainActor
    static func waitForExit(_ context: CheckContext, _ workspace: V1Workspace, project: String) async throws -> Bool {
        try await Waiter.until(timeout: Timing.claudeExitTimeout) {
            let tree = try await workspace.processTree()
            let tile = workspace.frontWindow.flatMap { workspace.tileState(project, in: $0) }
            return !tree.hasDescendant(of: context.pid, named: executable) && tile?.isClaudeRunning != true
        }
    }
}
