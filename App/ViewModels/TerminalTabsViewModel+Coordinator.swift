import CoreKit
import Foundation

/// The coordinator's tab in the hub project's terminal (Window → Coordinator, step 52; `CoordinatorLauncher`): a tab
/// that types `claude --name agent-tong --add-dir …` (`CoordinatorHub.line`) through New AI Session's flow
/// (`runAISession`), without reading or writing the user's agent choice. One per workspace: while a live tab is tagged
/// with the coordinator's name, it is selected instead. The tag is remembered with the restored tabs (`+Restore`).
///
/// A tagged tab whose shell is idle again (its `claude` quit, or a restored tab, which is a fresh shell) gets the line
/// typed again (HUB-C): only when the probe says the shell itself is in the foreground (`foregroundActivity()`), never
/// while another program runs there, and not while the tab's own start may still be on its way (`isAwaitingAgent`).
extension TerminalTabsViewModel {
    /// The live tab started as the coordinator, if any.
    var coordinatorTab: TerminalTab? {
        tabs.first { $0.claudeSessionName == CoordinatorHub.sessionName }
    }

    /// Selects the coordinator's tab and shows the panel (typing the line again there when its shell is idle), or
    /// opens one typing `line`. Waits for the login-shell environment first, so a workspace that has just opened does
    /// not drop the request. Returns once the tool check has answered (tests await it). Nothing after the workspace
    /// closed.
    func startCoordinatorSession(line: String) async {
        guard await waitForEnvironment() != nil, !isClosed else {
            return
        }
        let command: AISessionCommand
        do throws(AISessionCommandError) {
            command = try AISessionCommand(settingsValue: line)
        } catch {
            aiSessionNotice = nil
            showAISessionNotice(.invalidCommand(message: error.localizedDescription))
            onUserOpenedTab?()
            return
        }
        if let tab = coordinatorTab {
            select(id: tab.id)
            onUserOpenedTab?()
            await retypeIfIdle(command, in: tab)
            return
        }
        aiSessionNotice = nil
        await runAISession(command, sessionName: CoordinatorHub.sessionName) { [weak self] in
            Task { await self?.startCoordinatorSession(line: line) }
        }
    }

    /// Types `command` again in the coordinator's `tab` when its shell is idle. A first probe that sees an agent there
    /// ends the tab's wait for its start (`isAwaitingAgent`) and types nothing. Then the tool is checked (not found:
    /// the notice, nothing typed), the foreground is probed again, and the line goes out in the same main-actor turn as
    /// that answer. A tab still waiting for its own start, without a running shell, or closed meanwhile gets nothing.
    private func retypeIfIdle(_ command: AISessionCommand, in tab: TerminalTab) async {
        guard tab.isRunning, let session = tab.session, let environment else {
            return
        }
        let first = await session.foregroundActivity()
        if first.runsAIAgent {
            tab.isAwaitingAgent = false
        }
        guard first == .idle, !tab.isAwaitingAgent else {
            return
        }
        tab.isAwaitingAgent = true // A second trigger while this one checks types nothing.
        if let name = command.toolNameToCheck, await toolAvailability(of: name, in: environment) == .notFound {
            tab.isAwaitingAgent = false
            showAISessionNotice(.toolNotFound(name: name))
            return
        }
        guard isLive(tab, session: session), await session.foregroundActivity() == .idle, isLive(tab, session: session)
        else {
            tab.isAwaitingAgent = false
            return
        }
        aiSessionNotice = nil
        session.typeLine(command.line)
    }

    /// The workspace is open and `tab` is still one of its tabs, running `session`.
    private func isLive(_ tab: TerminalTab, session: any TerminalSession) -> Bool {
        !isClosed && tab.isRunning && tab.session === session && tabs.contains { $0.id == tab.id }
    }
}
