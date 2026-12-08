import CoreKit
import Foundation
import os

/// The composition root's Send to Coordinator… (G9): the facts from the registry (the sessions board's rows and the
/// tab's resume id), the changed files from the tab's workspace (G2), files written by `FileManagerHubHandoffWriter`,
/// the coordinator opened by the launcher (Window → Coordinator's path) and the line typed in the hub's coordinator
/// tab once Claude Code runs there.
extension AppEnvironment {
    struct HubHandoffParts {
        var store: any SettingsStore
        var registry: WorkspaceRegistry
        var windows: ProjectWindowsModel
        var switcher: AppKitProjectWindowSwitcher
        var launcher: CoordinatorLauncher
        var generalSettings: GeneralSettingsViewModel
        var logger: Logger
    }

    static func hubHandoff(_ parts: HubHandoffParts) -> HubHandoffViewModel {
        let registry = parts.registry
        let router = TerminalNotificationRouter(windows: parts.windows, workspaces: registry) {
            parts.switcher.bringForward(window: $0)
        }
        let launcher = parts.launcher
        let wait = HubHandoffPointerWait()
        let handoff = HubHandoffViewModel(.init(
            hubFolderPath: { parts.store.value(for: AppSettings.aiCoordinatorFolder) },
            inspector: FileManagerCoordinatorHubFolderInspector(),
            hasAgent: { target in
                guard let terminal = terminal(of: target, in: registry) else {
                    return false
                }
                return terminal.agentKind(ofTab: target.tab) != nil
            },
            isCoordinatorTab: { target in
                terminal(of: target, in: registry)?.coordinatorTab?.id == target.tab
            },
            session: { handoffSession(of: $0, in: registry) },
            changes: { target in
                await registry.existingWorkspace(for: target.project)?.sessionChanges
                    .handoffChanges(forTab: target.tab) ?? .notTracked
            },
            writer: FileManagerHubHandoffWriter(),
            reveal: { router.reveal($0) },
            openCoordinator: { [weak launcher] project in
                await launcher?.launch(presenter: nil, errors: registry.existingWorkspace(for: project)?.errors)
            },
            typePointer: { hub, line in
                let folder = await CoordinatorFolderResolver.resolved(hub) // As the launch opened it.
                return await wait.type {
                    await registry.openWorkspace(ofHub: folder)?.terminal.typeCoordinatorPointer(line) ?? false
                }
            },
            report: { project, error in
                guard let errors = registry.existingWorkspace(for: project)?.errors else {
                    return false
                }
                errors.report(error)
                return true
            },
            logger: parts.logger
        ))
        let (hubStored, folderChanged) = (launcher.onHubStored, parts.generalSettings.onCoordinatorFolderChange)
        launcher.onHubStored = { [weak handoff] in
            hubStored?()
            handoff?.refreshHubFolder()
        }
        parts.generalSettings.onCoordinatorFolderChange = { [weak handoff] in
            folderChanged?()
            handoff?.refreshHubFolder()
        }
        return handoff
    }

    /// The board's row of the tab (its state, context, branch) with the tab's resume id; `nil` while no agent runs.
    private static func handoffSession(
        of target: TerminalNotificationTarget, in registry: WorkspaceRegistry
    ) -> HubHandoffSession? {
        let moment = MenuBarMoment(instant: ContinuousClock.now, date: Date())
        let snapshot = MenuBarSessionsSnapshot(projects: registry.menuBarProjects, moment: moment)
        guard let row = snapshot.rows.first(where: { $0.target == target }) else {
            return nil
        }
        let tab = tab(of: target, in: registry)
        return HubHandoffSession(row: row, resumeID: tab?.runningAgent?.sessionID ?? tab?.agentFacts?.sessionID)
    }

    private static func terminal(
        of target: TerminalNotificationTarget, in registry: WorkspaceRegistry
    ) -> TerminalTabsViewModel? {
        registry.existingWorkspace(for: target.project)?.terminal
    }

    private static func tab(of target: TerminalNotificationTarget, in registry: WorkspaceRegistry) -> TerminalTab? {
        terminal(of: target, in: registry)?.tabs.first { $0.id == target.tab }
    }
}
