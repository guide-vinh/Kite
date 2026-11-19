import CoreKit
import Foundation
import os

/// Window → Coordinator, its shortcut and the rail's top tile (step 52): opens (or focuses) the hub folder's project
/// window and starts the coordinator's tab there (`TerminalTabsViewModel+Coordinator`).
///
/// The hub is `AppSettings.aiCoordinatorFolder`; not set yet, the folder picker asks for it (cancel: nothing). A
/// project (its own `CLAUDE.md`, no hub marker) is turned down by `CoordinatorFolderChooser`: never written, stored or
/// started in; a stored one is forgotten. The folder is validated as Open Folder… does (errors in the calling window's
/// banner, else the Welcome banner; a stored folder that fails it is cleared, so the next launch asks again). Without
/// a `CLAUDE.md` the user is asked whether to set it up; yes writes the template (existing files kept), no opens
/// nothing. Only then is a picked folder stored.
/// The project goes where the router puts it, as a normal project on the rail; its tab starts as soon as its
/// workspace exists: at once when the project is open, otherwise when the registry creates the workspace
/// (`workspaceCreated(_:)`; only the latest launch's request waits). The tab's `--add-dir` list is the rail's projects
/// at that moment, the hub left out.
@MainActor
final class CoordinatorLauncher {
    private let store: any SettingsStore
    private let chooser: CoordinatorFolderChooser
    private let opener: any ProjectFolderOpening
    private let confirmer: any CoordinatorSetupConfirming
    private let templates: any HubTemplateWriting
    /// Shows the project from outside a view (no presenter): `ProjectWindowRouter.placeFromSystem`.
    private let placeFromSystem: @MainActor (URL) -> Void
    /// Starts the coordinator in the open workspace of the hub with the line; `false` while it has no workspace.
    private let startSession: @MainActor (URL, String) -> Bool
    /// The rail's projects, in rail order.
    private let openProjectURLs: @MainActor () -> [URL]
    private let logger: Logger
    /// The hub of the latest launch, while its workspace did not exist yet (at most one).
    private var pendingHubs: Set<URL> = []
    /// Set while a launch asks or writes, so a second trigger meanwhile does nothing.
    private(set) var isLaunching = false

    init(
        store: any SettingsStore,
        chooser: CoordinatorFolderChooser,
        opener: any ProjectFolderOpening,
        confirmer: any CoordinatorSetupConfirming,
        templates: any HubTemplateWriting,
        placeFromSystem: @escaping @MainActor (URL) -> Void,
        startSession: @escaping @MainActor (URL, String) -> Bool,
        openProjectURLs: @escaping @MainActor () -> [URL],
        logger: Logger
    ) {
        self.store = store
        self.chooser = chooser
        self.opener = opener
        self.confirmer = confirmer
        self.templates = templates
        self.placeFromSystem = placeFromSystem
        self.startSession = startSession
        self.openProjectURLs = openProjectURLs
        self.logger = logger
    }

    /// The whole flow above. `presenter`: the calling view's (a new window can open); `nil` from outside a view.
    /// `errors`: the calling window's banner; `nil`: the Welcome banner.
    func launch(presenter: (any ProjectPresenting)?, errors: WorkspaceErrorReporter?) async {
        guard !isLaunching else {
            return
        }
        isLaunching = true
        defer { isLaunching = false }
        pendingHubs.removeAll() // Only the latest request waits; an older one must not start on a later plain open.
        guard let project = await hubProject(errors: errors) else {
            return
        }
        store.set(project.url.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        if let presenter {
            presenter.present(project)
        } else {
            placeFromSystem(project.url)
        }
        start(project.url)
    }

    /// The registry made the workspace of `url`: a pending coordinator starts there.
    func workspaceCreated(_ url: URL) {
        guard pendingHubs.contains(url) else {
            return
        }
        start(url)
    }

    /// The validated hub, set up: `nil` when the user cancelled or declined, or after reporting an error.
    private func hubProject(errors: WorkspaceErrorReporter?) async -> Project? {
        guard let folder = await storedOrPickedFolder() else {
            return nil
        }
        guard let project = await opener.open(folder, reportingTo: errors) else {
            // The error is shown; a stored folder that no longer opens is forgotten, so the next launch asks again.
            store.set("", for: AppSettings.aiCoordinatorFolder)
            return nil
        }
        guard await templates.needsSetup(project.url) else {
            return project
        }
        guard await confirmer.confirmSetup(in: project.url) else {
            logger.info("Coordinator hub setup declined")
            return nil
        }
        do throws(HubTemplateError) {
            _ = try await templates.writeTemplate(into: project.url)
            return project
        } catch {
            logger.error("Coordinator hub setup failed")
            if let errors {
                errors.report(error)
            } else {
                opener.report(.hubTemplate(error))
            }
            return nil
        }
    }

    private func storedOrPickedFolder() async -> URL? {
        let stored = store.value(for: AppSettings.aiCoordinatorFolder)
        guard !stored.isEmpty else {
            return await chooser.pickFolder()
        }
        let storedFolder = URL(filePath: stored, directoryHint: .isDirectory)
        let folder = await chooser.vetted(storedFolder)
        if folder != storedFolder {
            // The stored folder is a project, not the hub: forgotten, so it is never used again.
            store.set("", for: AppSettings.aiCoordinatorFolder)
        }
        return folder
    }

    private func start(_ hub: URL) {
        let line = CoordinatorHub.line(hub: hub, openProjects: openProjectURLs())
        if startSession(hub, line) {
            pendingHubs.remove(hub)
        } else {
            pendingHubs.insert(hub)
        }
    }
}
