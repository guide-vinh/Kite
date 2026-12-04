import Foundation
import os

/// UPDATEWAIT: the update relaunch waits for running terminal commands (`UpdateRelaunchGuard`). The guard probes every
/// open project's tabs (`TerminalTabsViewModel.updateBusyTabs`) and asks in the window of the first project with a busy
/// tab, brought forward first.
extension AppEnvironment {
    /// Makes the guard and hands it the updater's relaunch question; `updates` keeps it alive.
    static func holdUpdateRelaunch(
        on updates: UpdatesViewModel, registry: WorkspaceRegistry, appName: String, logger: Logger
    ) {
        let relaunchGuard = UpdateRelaunchGuard(
            busyTabs: { [weak registry] in
                await updateBusyTabs(in: registry?.openWorkspaces ?? [])
            },
            ask: { [weak registry] busy in
                await askToWait(busy, in: registry?.openWorkspaces ?? [], appName: appName)
            },
            logger: logger
        )
        updates.shouldPostponeRelaunch = { install in
            relaunchGuard.shouldPostponeRelaunch(install: install)
        }
    }

    /// Every open project's busy tabs, labeled with the project, in open order.
    private static func updateBusyTabs(in workspaces: [WorkspaceViewModel]) async -> [TerminalBusyTab] {
        var busy: [TerminalBusyTab] = []
        for workspace in workspaces {
            busy += await workspace.terminal.updateBusyTabs().map { $0.inProject(workspace.projectName) }
        }
        return busy
    }

    /// Asks in the window of the first project holding one of `busy`; a project closed meanwhile is probed again by
    /// the wait (Update When They Finish).
    private static func askToWait(
        _ busy: [TerminalBusyTab], in workspaces: [WorkspaceViewModel], appName: String
    ) async -> UpdateWaitChoice {
        let ids = Set(busy.map(\.tabID))
        guard let workspace = workspaces.first(where: { $0.terminal.tabs.contains { ids.contains($0.id) } }) else {
            return .whenTheyFinish
        }
        workspace.bringWindowForward()
        return await workspace.terminal.updateWaitPrompter.ask(UpdateWaitPrompt(appName: appName, entries: busy))
    }
}
