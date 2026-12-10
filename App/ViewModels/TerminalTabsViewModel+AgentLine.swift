import CoreKit
import Foundation

/// Typing an AI tool's line into a tab that is already open: the coordinator's line again in its tab (HUB-C,
/// `+Coordinator`) and Resume (G4, `+Resume`). Only when the probe says the shell itself is in the foreground
/// (`foregroundActivity()`), never while another program runs there, and not while the tab's own start may still be
/// on its way (`isAwaitingAgent`). The tool is checked as New AI Session checks it (`toolAvailability`, not found: the
/// notice, nothing typed), the foreground is probed again, and the line goes out in the same main-actor turn as that
/// answer.
extension TerminalTabsViewModel {
    /// What `typeAgentLine` did.
    enum AgentLineOutcome: Equatable {
        case typed
        /// Another program runs in the tab, or its own start is still on its way: nothing typed.
        case busy
        /// The tool was not found in the login shell: nothing typed, the notice shows.
        case toolNotFound
        /// No running shell, no environment yet, or the tab or the workspace closed meanwhile: nothing typed.
        case unavailable
    }

    /// Types `command` in `tab` when its shell is idle. A first probe that sees an agent there ends the tab's wait for
    /// its start (`isAwaitingAgent`) and types nothing. With `takesBaseline`, the session baseline (FR-GIT-21) is
    /// started once the tool is found and the line waits for it up to the hold limit, as New AI Session's does.
    @discardableResult
    func typeAgentLine(
        _ command: AISessionCommand, in tab: TerminalTab, takesBaseline: Bool
    ) async -> AgentLineOutcome {
        guard tab.isRunning, let session = tab.session, let environment else {
            return .unavailable
        }
        let first = await session.foregroundActivity()
        if first.runsAIAgent {
            tab.isAwaitingAgent = false
        }
        guard first == .idle, !tab.isAwaitingAgent else {
            return .busy
        }
        tab.isAwaitingAgent = true // A second trigger while this one checks types nothing.
        if let name = command.toolNameToCheck, await toolAvailability(of: name, in: environment) == .notFound {
            tab.isAwaitingAgent = false
            showAISessionNotice(.toolNotFound(name: name))
            return .toolNotFound
        }
        let launched = await recordingUsage(
            command, folder: folder(of: tab, session: session), environment: environment
        )
        let baseline = takesBaseline ? startSessionBaseline(for: tab, afterStart: false) : nil
        await waitForSessionBaseline(baseline)
        guard isLive(tab, session: session), await session.foregroundActivity() == .idle, isLive(tab, session: session)
        else {
            dropSessionBaseline(of: tab, hold: baseline)
            tab.isAwaitingAgent = false
            return .unavailable
        }
        aiSessionNotice = nil
        session.typeLine(launched.line)
        return .typed
    }

    /// The workspace is open and `tab` is still one of its tabs, running `session`.
    private func isLive(_ tab: TerminalTab, session: any TerminalSession) -> Bool {
        !isClosed && tab.isRunning && tab.session === session && tabs.contains { $0.id == tab.id }
    }
}
