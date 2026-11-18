import CoreKit
import Foundation

/// The coordinator's tab in the hub project's terminal (Window → Coordinator, step 52; `CoordinatorLauncher`): a tab
/// that types `claude --name agent-tong --add-dir …` (`CoordinatorHub.line`) through New AI Session's flow
/// (`runAISession`), without reading or writing the user's agent choice. One per workspace: while a live tab is tagged
/// with the coordinator's name, it is selected instead. The tag is not persisted, so a restored tab is not recognised.
extension TerminalTabsViewModel {
    /// The live tab started as the coordinator, if any.
    var coordinatorTab: TerminalTab? {
        tabs.first { $0.claudeSessionName == CoordinatorHub.sessionName }
    }

    /// Selects the coordinator's tab and shows the panel, or opens one typing `line`. Waits for the login-shell
    /// environment first, so a workspace that has just opened does not drop the request. Returns once the tool check
    /// has answered (tests await it). Nothing after the workspace closed.
    func startCoordinatorSession(line: String) async {
        guard await waitForEnvironment() != nil, !isClosed else {
            return
        }
        if let tab = coordinatorTab {
            select(id: tab.id)
            onUserOpenedTab?()
            return
        }
        aiSessionNotice = nil
        let command: AISessionCommand
        do throws(AISessionCommandError) {
            command = try AISessionCommand(settingsValue: line)
        } catch {
            showAISessionNotice(.invalidCommand(message: error.localizedDescription))
            onUserOpenedTab?()
            return
        }
        await runAISession(command, sessionName: CoordinatorHub.sessionName) { [weak self] in
            Task { await self?.startCoordinatorSession(line: line) }
        }
    }
}
