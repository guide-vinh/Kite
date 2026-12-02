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
            showAISessionNotice(.invalidCommand(error))
            onUserOpenedTab?()
            return
        }
        showCoordinatorHintIfNeeded()
        if let tab = coordinatorTab {
            select(id: tab.id)
            onUserOpenedTab?()
            await typeAgentLine(command, in: tab, takesBaseline: false) // Only when its shell is idle (`+AgentLine`).
            return
        }
        aiSessionNotice = nil
        await runAISession(command, sessionName: CoordinatorHub.sessionName) { [weak self] in
            Task { await self?.startCoordinatorSession(line: line) }
        }
    }

    /// Send to Coordinator… (G9): puts `text` at the coordinator's Claude Code prompt as a paste, never with Return,
    /// once the probe sees Claude Code in the coordinator tab's foreground; never at a shell prompt or into another
    /// program. Returns whether it typed (`false`: no such tab, its shell is idle or runs something else, or the tab
    /// changed while the probe ran).
    func typeCoordinatorPointer(_ text: String) async -> Bool {
        guard !isClosed, let tab = coordinatorTab, tab.isRunning, let session = tab.session,
              case let .running(names, includesClaude, includesCodex) = await session.foregroundActivity(),
              TerminalAgentKind.detect(
                  processNames: names, includesClaude: includesClaude, includesCodex: includesCodex
              ) == .claude,
              !isClosed, tab.session === session, coordinatorTab === tab
        else {
            return false
        }
        session.insert(text: text)
        return true
    }
}
