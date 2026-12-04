import Foundation
import LiveCheckCore

/// 43.1: `claude` (the harness's claude stub, never the real tool: `V1ClaudeCheck.stubLine`; its banner prints the
/// "⏺ Read(README.md)" / "⎿  Read 1 line" pair whose ⎿ join is judged) in `projects/p1`, in its Kite terminal tab;
/// the screen is recognised as V1.claude does (`V1ClaudeScreen`). It is quit with V1.claude's logic (Escape on the
/// trust question, else ⌃C twice; never a prompt) and no `claude` may be left. The ⎿ join itself is the catalog's
/// manual part (drawing; it needs a tool result, which needs a prompt the agent never sends). The project is closed.
struct T43ClaudeJoinCheck: Check {
    let id = "43.1"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        return try await t43.terminal.session(cleanup: {
            await t43.finishClean()
        }, { verdict in
            try await t43.terminal.open("\(FixtureContents.projectsFolder)/\(V1ClaudeCheck.project)")
            let isKite = try await t43.workspace.waitForTerminal()
            verdict.require(
                isKite, "the tab is a Kite terminal",
                seen: isKite ? "a Kite text area" : "no Kite text area"
            )
            guard isKite else { return }
            _ = try await kitePart(t43, &verdict)
        })
    }

    /// Returns whether the check may go on (Claude Code's interface showed, claude quit and the shell answered).
    @MainActor
    private func kitePart(_ t43: T43Driver, _ verdict: inout TerminalVerdict) async throws -> Bool {
        let context = t43.context
        let workspace = t43.workspace
        try await workspace.run(V1ClaudeCheck.stubLine(context))
        _ = try await workspace.waitForText(timeout: Timing.claudeStartTimeout) {
            V1ClaudeScreen.classify($0) != .unknown
        }
        let screen = V1ClaudeScreen.classify(workspace.terminalText)
        let shot = await context.screenshot()
        verdict.note("Kite screenshot \(shot.url?.lastPathComponent ?? "missing")")
        verdict.require(screen.isClaudeInterface, "Kite: Claude Code's interface shows", seen: "screen \(screen)")
        let exited = try await V1ClaudeCheck.quitClaude(
            context, workspace, screen: screen, interrupt: { try await workspace.interrupt() }
        )
        verdict.require(exited, "Kite: claude quits", seen: exited ? "no claude process left" : "still runs")
        guard exited, screen.isClaudeInterface else { return false }
        let answers = try await workspace.shellAnswers(tag: "t43-claude")
        verdict.require(answers, "Kite: the shell answers after claude", seen: answers ? "marker shown" : "no marker")
        return answers
    }
}
