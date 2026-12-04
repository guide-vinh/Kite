import ApplicationServices
import Foundation
import LiveCheckCore

/// LF.chat (LIVEFREE): p1 with the harness's claude stub running in its terminal (typed through the input gate:
/// the copy's command channel in background mode); the Chat control opens the Chat pane and closes it again (both
/// AXPress). The stub is stopped and the project closed at the end.
struct LiveFreeChatCheck: Check {
    let id = "LF.chat"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let project = LiveFreeLabels.chatProject
        do {
            try await workspace.openKiteProjects([project])
            let outcome = try await drive(context, workspace)
            await workspace.endSession(stopping: [])
            return outcome
        } catch {
            await workspace.endSession(stopping: [project])
            throw error
        }
    }

    @MainActor
    private func drive(_ context: CheckContext, _ workspace: V1Workspace) async throws -> CheckOutcome {
        var verdict = TerminalVerdict()
        try await workspace.run(V1ClaudeCheck.stubLine(context, project: LiveFreeLabels.chatProject))
        let enabled = try await Waiter.until(timeout: Timing.liveFreeChatWait) {
            toggle(workspace)?.isEnabled == true
        }
        verdict.require(enabled, "the Chat control is enabled on the claude tab", seen: enabled ? "enabled" : "off")
        guard enabled, let control = toggle(workspace) else { return verdict.outcome }
        try context.gate.press(control)
        let opened = try await Waiter.until(timeout: Timing.liveFreeChatWait) { closeButton(workspace) != nil }
        verdict.require(opened, "the control opens the Chat pane", seen: opened ? "\"Close Chat\" shown" : "no pane")
        context.resultScreenshot = await context.screenshot()
        verdict.note("claude pill: \(pillReadout(context, workspace))") // live0110: its title was cut to "✳…".
        guard opened, let again = toggle(workspace) else { return verdict.outcome }
        try context.gate.press(again)
        let closed = try await Waiter.until(timeout: Timing.liveFreeChatWait) { closeButton(workspace) == nil }
        verdict.require(closed, "pressing it again closes the pane", seen: closed ? "no pane" : "still open")
        // The stub ends before the project closes: closing over a running program asks Terminate / Cancel, and that
        // question brings the copy to the front (measured in background mode, LIVEFREE1).
        let exited = try await V1ClaudeCheck.quitClaude(
            context, workspace, screen: V1ClaudeScreen.classify(workspace.terminalText),
            project: LiveFreeLabels.chatProject
        ) { try await workspace.interrupt() }
        verdict.require(exited, "the claude stub quits with ⌃C", seen: exited ? "exited" : "still running")
        return verdict.outcome
    }

    /// The first pill's VoiceOver title, tooltip (set only while its title is cut) and width, for the verdict.
    @MainActor
    private func pillReadout(_ context: CheckContext, _ workspace: V1Workspace) -> String {
        guard let window = workspace.frontWindow,
              let pill = TerminalDriver(context: context).pills(in: window).first
        else { return "none" }
        let width = TerminalAX.frame(of: pill).map { "\(Int($0.width)) pt" } ?? "?"
        return "title \"\(pill.label ?? pill.title ?? "")\", tooltip \"\(pill.help ?? "")\", \(width)"
    }

    @MainActor
    private func toggle(_ workspace: V1Workspace) -> AXElement? {
        workspace.frontWindow.flatMap {
            AXSearch.first(AXQuery(role: kAXButtonRole, label: LiveFreeLabels.chatToggle), under: $0)
        }
    }

    @MainActor
    private func closeButton(_ workspace: V1Workspace) -> AXElement? {
        workspace.frontWindow.flatMap {
            AXSearch.first(AXQuery(role: kAXButtonRole, label: LiveFreeLabels.chatClose), under: $0)
        }
    }
}
