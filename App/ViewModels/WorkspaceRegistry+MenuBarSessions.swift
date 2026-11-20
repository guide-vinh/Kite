import Foundation

/// The menu bar's AI sessions read the open projects from the registry (step 51): rail order, the rail's names, and per
/// project the tabs the last probe round saw running an agent (`agentKind(ofTab:)`) on a shell that still runs. Every
/// read is observable (the open list, the tabs, their state and bell, the panel's agent tab ids), so no polling here.
extension WorkspaceRegistry: MenuBarSessionSource {
    var menuBarProjects: [MenuBarProjectFacts] {
        openProjectURLs.compactMap { url in
            existingWorkspace(for: url).map { workspace in
                MenuBarProjectFacts(
                    url: url, name: workspace.project.name, agentTabs: Self.agentTabs(of: workspace.terminal)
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
        terminal.tabs.compactMap { tab in
            guard tab.isRunning, let agent = terminal.agentKind(ofTab: tab.id) else {
                return nil
            }
            return MenuBarTabFacts(
                tabID: tab.id, title: tab.displayTitle, agent: agent, agentState: tab.agentState,
                bellMarked: tab.bell.isMarked, stateSince: tab.agentStateSince, seenSince: tab.agentSeenSince
            )
        }
    }
}
