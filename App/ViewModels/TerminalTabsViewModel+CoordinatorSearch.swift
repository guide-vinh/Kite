import CoreKit
import Foundation

/// Finding the Claude Code session that already runs in the hub (HUBICON): one typed by hand (`claude`,
/// `claude --continue`, `claude --resume`) or started by New AI Session counts as much as the one Kite named. Every
/// answer is a probe made at the trigger (`claudePromptSession`, `shellWorkingDirectory()`), never a cached state.
/// Codex does not count.
extension TerminalTabsViewModel {
    /// The coordinator's tab while Claude Code runs in it, else another tab in whose shell Claude Code runs in the hub
    /// folder itself, which becomes the coordinator's tab; `nil` when there is neither. The tabs are probed one by one,
    /// best first, so the answer is used in the turn it arrives.
    func runningCoordinatorTab() async -> TerminalTab? {
        if let tab = coordinatorTab, await claudePromptSession(of: tab) != nil {
            tab.isAwaitingAgent = false // The start it waited for has happened.
            if await belongsToHub(tab), coordinatorTab === tab {
                return tab
            }
            if adoptedCoordinatorTabID == tab.id {
                adoptedCoordinatorTabID = nil // The user runs Claude Code for another folder in that tab now.
                tabsDidChange()
            }
        }
        for tab in tabsByUse {
            guard await isInHubFolder(tab), await claudePromptSession(of: tab) != nil else {
                continue
            }
            tab.isAwaitingAgent = false
            if coordinatorTab !== tab {
                adoptedCoordinatorTabID = tab.id
                tabsDidChange()
            }
            return tab
        }
        return nil
    }

    /// Whether a Claude Code session in the coordinator's `tab` is the hub's: always under the coordinator's name, else
    /// only in the hub folder (the user may have left it in a tab that was picked).
    func belongsToHub(_ tab: TerminalTab) async -> Bool {
        if tab.claudeSessionName == CoordinatorHub.sessionName {
            return true
        }
        return await isInHubFolder(tab)
    }

    /// Records that the tab `id` was shown or took the keyboard (`tabsByUse`).
    func noteTabUsed(_ id: UUID) {
        recentTabIDs = [id] + recentTabIDs.filter { other in other != id && tabs.contains { $0.id == other } }
    }

    /// The tab the user acts on, the panel's selected one, the most recently used ones, then the rest in tab order.
    private var tabsByUse: [TerminalTab] {
        var seen: Set<UUID> = []
        let ids = [actingTabID, selectedTabID].compactMap(\.self) + recentTabIDs + tabs.map(\.id)
        return ids.filter { seen.insert($0).inserted }.compactMap { id in tabs.first { $0.id == id } }
    }

    /// Whether the shell of `tab` is in this project's folder itself, not a subfolder; `false` when it cannot be read.
    private func isInHubFolder(_ tab: TerminalTab) async -> Bool {
        guard tab.isRunning, let folder = await tab.session?.shellWorkingDirectory() else {
            return false
        }
        return await CoordinatorHub.isSameFolder(
            CoordinatorFolderResolver.resolved(folder), CoordinatorFolderResolver.resolved(projectRoot)
        )
    }
}
