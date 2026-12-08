import Foundation

/// The menu bar's AI sessions read the open projects from the registry (steps 51, 52): rail order, the rail's names,
/// and per project its branch and the tabs the last probe round saw running an agent (`agentKind(ofTab:)`) on a shell
/// that still runs. Every read is observable (the open list, the git state, the tabs, their title, state, bell and
/// facts, the panel's agent tab ids), so no polling here; the last output time is not, and is read when the panel
/// draws.
extension WorkspaceRegistry: MenuBarSessionSource {
    var menuBarProjects: [MenuBarProjectFacts] {
        openProjectURLs.compactMap { url in
            existingWorkspace(for: url).map { workspace in
                MenuBarProjectFacts(
                    url: url, name: workspace.project.name, branch: BranchAccessory(state: workspace.git.state)?.head,
                    agentTabs: Self.agentTabs(of: workspace.terminal)
                )
            }
        }
    }

    func canStartAISession(in url: URL) -> Bool {
        existingWorkspace(for: url)?.terminal.canStartAISession ?? false
    }

    func startAISession(in url: URL) {
        existingWorkspace(for: url)?.terminal.newAISession()
    }

    private static func agentTabs(of terminal: TerminalTabsViewModel) -> [MenuBarTabFacts] {
        let coordinator = terminal.coordinatorTab
        return terminal.tabs.compactMap { tab in
            guard tab.isRunning, let agent = terminal.agentKind(ofTab: tab.id) else {
                return nil
            }
            return MenuBarTabFacts(
                tabID: tab.id, title: TerminalTabDisplayTitle.make(sessionTitle: tab.title, shellName: tab.shellName),
                customName: tab.customName, sessionName: tab.claudeSessionName, agent: agent,
                agentState: tab.agentState, bellMarked: tab.bell.isMarked, stateSince: tab.agentStateSince,
                seenSince: tab.agentSeenSince, lastOutputAt: tab.lastOutputAt, facts: tab.agentFacts,
                contextSamples: tab.contextSamples, isCoordinator: tab === coordinator
            )
        }
    }
}
