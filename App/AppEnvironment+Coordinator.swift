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

    /// The hub folder's chooser for Settings' Choose…: its panel opens in the folder holding the current window's
    /// active project.
    static func coordinatorFolderChooser(windows: ProjectWindowsModel) -> CoordinatorFolderChooser {
        CoordinatorFolderChooser.panel { [weak windows] in
            let current = windows.flatMap { model in model.currentWindow.flatMap(model.activeProject(in:)) }
            return CoordinatorHub.pickerStartingDirectory(currentProject: current)
        }
    }
}
