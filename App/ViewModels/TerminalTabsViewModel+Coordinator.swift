import CoreKit
import Foundation

/// The coordinator's tab in the hub project's terminal (Window → Coordinator, step 52; `CoordinatorLauncher`).
/// A trigger shows the Claude Code session that already runs in the hub folder, whoever started it (HUBICON,
/// `+CoordinatorSearch`). When none runs, it types `claude --name agent-tong --add-dir …` (`CoordinatorHub.line`)
/// through New AI Session's flow (`runAISession`), without reading or writing the user's agent choice: in the
/// coordinator's tab when there is one, else in a new tab.
///
/// A coordinator tab whose shell is idle again (its `claude` quit, or a restored tab, which is a fresh shell) gets the
/// line typed again (HUB-C): only when the probe says the shell itself is in the foreground (`foregroundActivity()`),
/// never while another program runs there, and not while the tab's own start may still be on its way
/// (`isAwaitingAgent`).
extension TerminalTabsViewModel {
    /// The project's one coordinator tab: the tab picked because Claude Code ran in it (`adoptedCoordinatorTabID`),
    /// else the one Kite started under the coordinator's name. Both are remembered with the restored tabs
    /// (`+Restore`).
    var coordinatorTab: TerminalTab? {
        tabs.first { $0.id == adoptedCoordinatorTabID }
            ?? tabs.first { $0.claudeSessionName == CoordinatorHub.sessionName }
    }

    /// Shows the coordinator as above, with the panel. Waits for the login-shell environment first, so a workspace that
    /// has just opened does not drop the request. Returns once the tool check has answered (tests await it). Nothing
    /// after the workspace closed.
    func startCoordinatorSession(line: String) async {
        guard await waitForEnvironment() != nil, !isClosed else {
            return
        }
        let command: AISessionCommand
        do throws(AISessionCommandError) {
            command = try AISessionCommand(settingsValue: line)
        } catch {
            aiSessionNotice = nil
            showAISessionNotice(.invalidCommand(error))
            onUserOpenedTab?()
            return
        }
        showCoordinatorHintIfNeeded()
        if let running = await runningCoordinatorTab() {
            select(id: running.id) // Nothing is typed into a running session.
            onUserOpenedTab?()
            return
        }
        guard !isClosed else {
            return
        }
        // Read after the probes: another trigger may have opened the tab meanwhile; this one must not open a second.
        if let tab = coordinatorTab {
            await showIdleCoordinator(tab, command: command)
            return
        }
        aiSessionNotice = nil
        await runAISession(command, sessionName: CoordinatorHub.sessionName, recordsUsage: true) { [weak self] in
            Task { await self?.startCoordinatorSession(line: line) }
        }
    }

    /// Send to Coordinator… (G9): puts `text` at the coordinator's Claude Code prompt as a paste, never with Return,
    /// once the probe sees Claude Code in the coordinator tab's foreground; never at a shell prompt or into another
    /// program. Returns whether it typed (`false`: no such tab, its shell is idle or runs something else, or the tab
    /// changed while the probe ran). The probe is the Chat composer's too (`+ClaudePrompt`).
    func typeCoordinatorPointer(_ text: String) async -> Bool {
        guard let tab = coordinatorTab, await belongsToHub(tab), let session = await claudePromptSession(of: tab),
              coordinatorTab === tab
        else {
            return false
        }
        session.insert(text: text)
        return true
    }

    /// Selects the coordinator's tab, in which no Claude Code runs, and types the line when its shell is idle
    /// (`+AgentLine`). A tab picked earlier is from then on one Kite started under the coordinator's name.
    private func showIdleCoordinator(_ tab: TerminalTab, command: AISessionCommand) async {
        select(id: tab.id)
        onUserOpenedTab?()
        let outcome = await typeAgentLine(command, in: tab, takesBaseline: false)
        if outcome == .typed, tab.claudeSessionName != CoordinatorHub.sessionName {
            tab.claudeSessionName = CoordinatorHub.sessionName
            tabsDidChange()
        }
    }
}
