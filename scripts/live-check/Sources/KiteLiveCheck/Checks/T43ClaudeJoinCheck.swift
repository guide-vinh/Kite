import Foundation
import LiveCheckCore

/// 43.1: `claude` (the harness's claude stub, never the real tool: `V1ClaudeCheck.stubLine`; its banner prints the
/// "⏺ Read(README.md)" / "⎿  Read 1 line" pair whose ⎿ join is judged) in `projects/p1`, first in a tab of the default
/// engine (Kite, Settings > Shell > "Kite terminal" on, G1), then in a new tab after switching it off. SwiftTerm
/// shows no AX text, so there the start is seen in `ps` (a `claude` process under the copy) and the screenshot is
/// taken after a settle; in the Kite engine the screen is recognised as V1.claude does (`V1ClaudeScreen`). Either
/// way it is quit with V1.claude's logic (Escape on the trust question, else ⌃C twice; never a prompt) and no
/// `claude` may be left. The ⎿ join itself is the catalog's manual part (drawing; it needs a tool result, which
/// needs a prompt the agent never sends). The switch is put back, the project closed. With `--engine` only the forced
/// engine's half runs (the switch set to it, a new tab of it), and the switch is put back to the forced engine.
struct T43ClaudeJoinCheck: Check {
    let id = "43.1"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        let forced = context.forcedEngine
        var engineBefore: Bool?
        return try await t43.terminal.session(cleanup: {
            if let back = engineBefore.map({ forced?.isKite ?? $0 }) {
                await t43.terminal
                    .logging("putting the engine switch back") { try await t43.setKiteEngine(back) }
            }
            await t43.finishClean()
        }, { verdict in
            try await t43.workspace.clearEngineSetting()
            try await t43.terminal.open("\(FixtureContents.projectsFolder)/\(V1ClaudeCheck.project)")
            if let forced {
                engineBefore = try await t43.setKiteEngine(forced.isKite)
                try await forcedPart(forced, t43, &verdict)
                return
            }
            let firstIsKite = try await t43.workspace.waitForTerminal()
            verdict.require(
                firstIsKite, "the first tab uses the default engine (Kite)",
                seen: firstIsKite ? "a Kite text area" : "no Kite text area"
            )
            guard firstIsKite else { return }
            guard try await kitePart(t43, &verdict) else { return }
            engineBefore = try await t43.setKiteEngine(false)
            try await t43.terminal.newTab()
            let window = try t43.terminal.window()
            let secondIsSwiftTerm = try await Waiter.until(timeout: Timing.terminalUIWait) {
                t43.workspace.terminal(in: window) == nil
            }
            verdict.require(
                secondIsSwiftTerm, "the new tab uses the SwiftTerm engine",
                seen: secondIsSwiftTerm ? "no Kite text area" : "a Kite text area"
            )
            guard secondIsSwiftTerm else { return }
            _ = try await swiftTermPart(t43, &verdict)
        })
    }

    /// `--engine`: only the forced engine's half, in a new tab of that engine.
    @MainActor
    private func forcedPart(
        _ engine: TerminalEngine,
        _ t43: T43Driver,
        _ verdict: inout TerminalVerdict
    ) async throws {
        verdict.note("engine forced to \(engine.rawValue) by --engine: only that engine's half runs")
        try await t43.terminal.newTab()
        let hasKiteText = try await t43.workspace.waitForTerminal()
        verdict.require(
            hasKiteText == engine.isKite,
            "the new tab uses the forced engine (\(engine.rawValue))",
            seen: hasKiteText ? "a Kite text area" : "no Kite text area"
        )
        guard hasKiteText == engine.isKite else { return }
        if engine.isKite {
            _ = try await kitePart(t43, &verdict)
        } else {
            _ = try await swiftTermPart(t43, &verdict)
        }
    }

    /// Returns whether the check may go on (claude started and quit).
    @MainActor
    private func swiftTermPart(_ t43: T43Driver, _ verdict: inout TerminalVerdict) async throws -> Bool {
        let context = t43.context
        try await t43.terminal.type(V1ClaudeCheck.stubLine(context))
        let started = try await Waiter.until(timeout: Timing.claudeStartTimeout) { try await claudeRuns(t43) }
        verdict.require(started, "SwiftTerm: claude starts", seen: started ? "a claude process under the copy" : "none")
        guard started else { return false }
        try await Waiter.pause(Timing.t43ClaudeDrawSettle)
        let shot = await context.screenshot()
        verdict.note("SwiftTerm screenshot \(shot.url?.lastPathComponent ?? "missing")")
        let exited = try await V1ClaudeCheck.quitClaude(
            context, t43.workspace, screen: .unknown, interrupt: { try await t43.terminal.interrupt() }
        )
        verdict.require(
            exited,
            "SwiftTerm: claude quits (⌃C ⌃C)",
            seen: exited ? "no claude process left" : "still runs"
        )
        return exited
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

    @MainActor
    private func claudeRuns(_ t43: T43Driver) async throws -> Bool {
        try await t43.workspace.processTree().hasDescendant(of: t43.context.pid, named: V1ClaudeCheck.executable)
    }
}
