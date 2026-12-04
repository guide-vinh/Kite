import ApplicationServices
import Foundation
import LiveCheckCore

/// HUB.dash (HUBV2, `--mode background`): the Coordinator dashboard in the fixture hub. ⌃⌥⌘D through the copy's
/// command channel shows the hidden panel; the decision card and the Supervisor rows are read by AX; Answer in
/// Coordinator (AXPress), with Claude Code not running in the coordinator tab, starts the coordinator there (its line
/// runs the stub, which `HubDashSetup` put first on PATH) and types the draft once it runs: the stub's echo shows the
/// draft and no Return. The stub quits by its cue, then ⌃⌥⌘D hides the panel.
struct HubDashCheck: Check {
    let id = "HUB.dash"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let setup = HubDashSetup(context: context, workspace: workspace)
        do {
            try await setup.prepare()
            let outcome = try await drive(context, workspace, setup)
            await workspace.endSession(stopping: [])
            await setup.cleanUp()
            return outcome
        } catch {
            try? setup.cue(.quit, sequence: Limits.hubDashQuitSequence) // try?: the stub may not run; cleanup goes on.
            await workspace.endSession(stopping: [])
            await setup.cleanUp()
            throw error
        }
    }

    @MainActor
    private func drive(_ context: CheckContext, _ workspace: V1Workspace, _ setup: HubDashSetup) async throws
        -> CheckOutcome
    {
        var verdict = TerminalVerdict()
        let panel = HubDashPanel(workspace: workspace)
        verdict.note("panel at open: \(panel.isShown ? "shown" : "hidden")")
        guard try await setup.armStub() else {
            verdict.require(false, "claude resolves to the stub in the coordinator tab", seen: "another command")
            return verdict.outcome
        }
        try await toggle(context, panel, until: true)
        try await panel.showOverStripIfNeeded(context)
        let shown = try await Waiter.until(timeout: Timing.hubDashWait) { panel.isShown }
        verdict.require(shown, "⌃⌥⌘D shows the dashboard", seen: shown ? "panel shown" : "no panel")
        guard shown else { return verdict.outcome }
        readRows(panel, &verdict)
        context.resultScreenshot = await context.screenshot(windowTitle: workspace.frontWindow?.title)
        try await answer(context, workspace, panel, &verdict)
        try setup.cue(.quit, sequence: Limits.hubDashQuitSequence)
        let ended = try await workspace.waitForText(timeout: Timing.hubDashWait) {
            $0.contains(AgentStubScript.exitLine)
        }
        verdict.require(ended, "the stub quits by its cue", seen: ended ? "exited" : "still running")
        try await toggle(context, panel, until: false)
        let hidden = try await Waiter.until(timeout: Timing.hubDashWait) { !panel.isShown }
        verdict.require(hidden, "⌃⌥⌘D hides the dashboard again", seen: hidden ? "no panel" : "still shown")
        _ = await context.screenshot(windowTitle: workspace.frontWindow?.title)
        return verdict.outcome
    }

    @MainActor
    private func readRows(_ panel: HubDashPanel, _ verdict: inout TerminalVerdict) {
        let sections = [HubDashFixture.decisionsSection, HubDashFixture.supervisorsSection]
        let titles = sections.filter { panel.hasHeading($0) }
        verdict.require(titles == sections, "both sections show", seen: titles.joined(separator: ", "))
        let card = panel.hasText(HubDashFixture.decision)
        verdict.require(card, "the decision card shows alder's question", seen: card ? "shown" : "not found")
        let rows = HubDashFixture.projects.filter { panel.mentions($0) }
        verdict.require(rows == HubDashFixture.projects, "every project is listed", seen: rows.joined(separator: ", "))
        let answers = panel.buttons(HubDashFixture.answerButton).count
        verdict.require(answers == 1, "one Answer in Coordinator (the one card)", seen: "\(answers)")
    }

    @MainActor
    private func answer(
        _ context: CheckContext, _ workspace: V1Workspace, _ panel: HubDashPanel, _ verdict: inout TerminalVerdict
    ) async throws {
        guard let button = panel.buttons(HubDashFixture.answerButton).first else { return }
        try context.gate.press(button)
        let typed = try await workspace.waitForText(timeout: Timing.hubDashDraftWait) { text in
            HubDashFixture.showsDraft(in: text)
        }
        let text = workspace.terminalText
        verdict.require(
            HubDashFixture.contains(text, ignoringWraps: AgentStubKind.claude.bannerMarker),
            "Answer starts the coordinator (its line runs the stub)", seen: typed ? "stub banner shown" : "no banner"
        )
        let tail = text.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .suffix(Limits.hubDashShownLines).joined(separator: " ⏎ ")
        verdict.require(
            typed, "the draft is typed at the coordinator's prompt", seen: typed ? "echoed" : "not seen; last: \(tail)"
        )
        let sent = text.contains(AgentStubScript.returnMark)
        verdict.require(!sent, "the draft is not sent (no Return)", seen: sent ? "a Return was read" : "no Return")
        _ = await context.screenshot(windowTitle: workspace.frontWindow?.title)
    }

    /// ⌃⌥⌘D through the command channel until the panel is `shown` (at most twice: the seeded state may not apply).
    @MainActor
    private func toggle(_ context: CheckContext, _ panel: HubDashPanel, until shown: Bool) async throws {
        for _ in 0 ..< Limits.hubDashToggleAttempts where panel.isShown != shown {
            try await context.gate.send(KeyStroke(.d, [.control, .option, .command]))
            _ = try await Waiter.until(timeout: Timing.hubDashWait) { panel.isShown == shown }
        }
    }
}
