import CoreKit
import Foundation
import os

/// The composition root's coordinator (Window → Coordinator, step 52): the launcher over the default hub (S53), the
/// picker, the router and the registry, which tells it when a workspace is made.
extension AppEnvironment {
    static func coordinatorLauncher(
        store: any SettingsStore,
        picker: ProjectPickerViewModel,
        registry: WorkspaceRegistry,
        router: ProjectWindowRouter,
        logger: Logger
    ) -> CoordinatorLauncher {
        let launcher = CoordinatorLauncher(.init(
            store: store,
            inspector: FileManagerCoordinatorHubFolderInspector(),
            defaultHub: .userDocuments(),
            opener: picker,
            templates: FileManagerHubTemplateWriter(bundle: .main, logger: logger),
            placeFromSystem: { [weak router] in router?.placeFromSystem($0) },
            startSession: { [weak registry] hub, line in
                guard let terminal = registry?.existingWorkspace(for: hub)?.terminal else {
                    return false
                }
                Task { await terminal.startCoordinatorSession(line: line) }
                return true
            },
            showNotice: { [weak registry] hub, notice in registry?.existingWorkspace(for: hub)?.errors.report(notice) },
            openProjectURLs: { [weak registry] in registry?.openProjectURLs ?? [] },
            logger: logger
        ))
        registry.onWorkspaceCreated = { [weak launcher] in launcher?.workspaceCreated($0) }
        return launcher
    }

    /// What the coordinator's introduction is built from.
    struct CoordinatorIntroParts {
        var store: any SettingsStore
        var launcher: CoordinatorLauncher
        var chooser: CoordinatorFolderChooser
        var registry: WorkspaceRegistry
        var windows: ProjectWindowsModel
        var terms: TermsViewModel
        var generalSettings: GeneralSettingsViewModel
    }

    /// The introduction (HUBINTRO) over the launcher, Settings' chooser, the frontmost window's project and the
    /// coordinator tab of the stored hub folder's workspace.
    static func coordinatorIntro(_ parts: CoordinatorIntroParts) -> CoordinatorIntroViewModel {
        let (launcher, registry, windows) = (parts.launcher, parts.registry, parts.windows)
        let (chooser, terms) = (parts.chooser, parts.terms)
        let intro = CoordinatorIntroViewModel(.init(
            store: parts.store,
            launch: { [weak launcher] presenter, errors, folder in
                await launcher?.launch(presenter: presenter, errors: errors, folder: folder) ?? false
            },
            plannedHub: { [weak launcher] in await launcher?.plannedHubFolder(choice: $0) },
            chooseFolder: { [weak chooser] in await chooser?.pickFolder() },
            currentProject: { [weak windows] in
                windows.flatMap { model in model.currentWindow.flatMap(model.activeProject(in:)) }
            },
            tileState: { [weak registry] in registry?.coordinatorTileState(ofHub: $0) ?? .none },
            isAllowed: { [weak terms] in terms?.isAccepted ?? true }
        ))
        let refresh: @MainActor () -> Void = { [weak intro] in
            Task { await intro?.refreshHubFolder() }
        }
        launcher.onHubStored = refresh // Send to Coordinator… and the dashboard chain theirs after it.
        parts.generalSettings.onCoordinatorFolderChange = refresh
        refresh()
        return intro
    }

    /// The hub folder's chooser for Settings' Choose…: its panel opens in the folder holding the current window's
    /// active project.
    static func coordinatorFolderChooser(windows: ProjectWindowsModel) -> CoordinatorFolderChooser {
        CoordinatorFolderChooser.panel { [weak windows] in
            let current = windows.flatMap { model in model.currentWindow.flatMap(model.activeProject(in:)) }
            return CoordinatorHub.pickerStartingDirectory(currentProject: current)
        }
    }
}
