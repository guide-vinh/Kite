import CoreKit
import Foundation
import os

/// The composition root's Coordinator dashboard (HUBV2): files read by `FileManagerHubDashboardReader`, watched by the
/// workspaces' FSEvents watcher, live tabs from the sessions board's source; its actions go through the flows that
/// exist: the board's router (Jump to Session), the picker and the window router (Open Project), New AI Session
/// (Start Supervisor, `HubSupervisorStarter`), Send to Coordinator… (`HubHandoffViewModel`) and the coordinator tab's
/// paste (Answer in Coordinator, never Return; Window → Coordinator's path starts the Coordinator first when Claude
/// Code does not run there).
extension AppEnvironment {
    struct HubDashboardParts {
        var store: any SettingsStore
        var registry: WorkspaceRegistry
        var windows: ProjectWindowsModel
        var switcher: AppKitProjectWindowSwitcher
        var picker: ProjectPickerViewModel
        var router: ProjectWindowRouter
        var board: SessionsBoardViewModel
        var handoff: HubHandoffViewModel
        var launcher: CoordinatorLauncher
        var generalSettings: GeneralSettingsViewModel
        var watcher: any FileWatcher
        var logger: Logger
    }

    static func hubDashboard(_ parts: HubDashboardParts) -> HubDashboardViewModel {
        let (registry, board) = (parts.registry, parts.board)
        let dashboard = HubDashboardViewModel(.init(
            store: parts.store,
            reader: FileManagerHubDashboardReader(
                home: FileManager.default.homeDirectoryForCurrentUser, logger: parts.logger
            ),
            watcher: parts.watcher,
            live: { [weak registry, weak board] in
                guard let registry, let board else {
                    return .none
                }
                return HubLiveSessions(projects: registry.menuBarProjects, moment: board.moment)
            },
            now: { [weak board] in board?.wallNow ?? Date() },
            boardAppeared: { [weak board] in board?.boardAppeared() },
            boardDisappeared: { [weak board] in board?.boardDisappeared() },
            actions: hubDashboardActions(parts),
            logger: parts.logger
        ))
        let (launcher, settings) = (parts.launcher, parts.generalSettings)
        let (hubStored, folderChanged) = (launcher.onHubStored, settings.onCoordinatorFolderChange)
        launcher.onHubStored = { [weak dashboard] in
            hubStored?()
            dashboard?.refreshHubFolder()
        }
        settings.onCoordinatorFolderChange = { [weak dashboard] in
            folderChanged?()
            dashboard?.refreshHubFolder()
        }
        return dashboard
    }

    private static func hubDashboardActions(_ parts: HubDashboardParts) -> HubDashboardActions {
        let (registry, picker, router, handoff) = (parts.registry, parts.picker, parts.router, parts.handoff)
        let notifications = TerminalNotificationRouter(
            windows: parts.windows,
            workspaces: registry
        ) { [switcher = parts.switcher] in
            switcher.bringForward(window: $0)
        }
        let hubErrors = { @MainActor [store = parts.store] () -> WorkspaceErrorReporter? in
            let path = store.value(for: AppSettings.aiCoordinatorFolder)
            return path.isEmpty ? nil : registry.existingWorkspace(for: URL(
                filePath: path,
                directoryHint: .isDirectory
            ))?.errors
        }
        let starter = hubSupervisorStarter(parts, hubErrors: hubErrors)
        return HubDashboardActions(
            jump: { notifications.open($0) },
            openProject: { [weak picker, weak router] folder in
                guard let project = await picker?.open(folder, reportingTo: hubErrors()) else {
                    return // The error is shown.
                }
                router?.placeFromSystem(project.url)
            },
            startSupervisor: { await starter.start($0) },
            send: { [weak handoff] in await handoff?.begin($0, reveal: true) },
            typeInCoordinator: { [weak registry] hub, text in
                await registry?.existingWorkspace(for: hub)?.terminal.typeCoordinatorPointer(text) ?? false
            },
            startCoordinator: { [weak launcher = parts.launcher] hub in
                _ = await launcher?.launch(presenter: nil, errors: hubErrors(), folder: hub) // Its errors are shown.
            },
            typeWhenCoordinatorReady: { [weak registry] hub, text in
                await HubHandoffPointerWait().type {
                    await registry?.existingWorkspace(for: hub)?.terminal.typeCoordinatorPointer(text) ?? false
                }
            },
            report: { [weak registry] hub, error in registry?.existingWorkspace(for: hub)?.errors.report(error) }
        )
    }

    /// Start Supervisor: the project opened as Open Folder… does, then New AI Session there once its shell
    /// environment is ready, under `projects.md`'s session name and agent when it lists them; a workspace made later
    /// starts it then (the registry's `onWorkspaceCreated`, chained).
    private static func hubSupervisorStarter(
        _ parts: HubDashboardParts, hubErrors: @escaping @MainActor () -> WorkspaceErrorReporter?
    ) -> HubSupervisorStarter {
        let (registry, picker, router) = (parts.registry, parts.picker, parts.router)
        let starter = HubSupervisorStarter(.init(
            open: { [weak picker] folder in await picker?.open(folder, reportingTo: hubErrors())?.url },
            place: { [weak router] in router?.placeFromSystem($0) },
            startSession: { [weak registry] url, launch in
                guard let terminal = registry?.existingWorkspace(for: url)?.terminal else {
                    return false
                }
                Task {
                    _ = await terminal.waitForEnvironment()
                    await terminal.startAISession(agent: launch.agent, sessionName: launch.sessionName)
                }
                return true
            }
        ))
        let previous = registry.onWorkspaceCreated
        registry.onWorkspaceCreated = { [weak starter] url in
            previous?(url)
            starter?.workspaceCreated(url)
        }
        return starter
    }
}
