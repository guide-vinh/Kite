import CoreKit
import Foundation
import os

/// Window → Coordinator, its shortcut and the rail's top tile (step 52): opens (or focuses) the hub folder's project
/// window and starts the coordinator's tab there (`TerminalTabsViewModel+Coordinator`).
///
/// The hub is `AppSettings.aiCoordinatorFolder` when it is a hub, or a folder without `CLAUDE.md` (chosen in
/// Settings). Otherwise (none stored, gone, or a project: never written into) there is no picker and no question
/// (S53): the default hub (`CoordinatorDefaultHubLocator`, `Documents/Kite Hub`) is used, created when missing; a
/// stored folder replaced that way is named once in the hub window's banner (`CoordinatorHubNotice`). A hub without
/// `CLAUDE.md` gets the template (existing files kept). The folder is validated as Open Folder… does (errors in the
/// calling window's banner, else the Welcome banner); only then is it stored.
/// The project goes where the router puts it, as a normal project on the rail; its tab starts as soon as its
/// workspace exists: at once when the project is open, otherwise when the registry creates the workspace
/// (`workspaceCreated(_:)`; only the latest launch's request waits). The tab's `--add-dir` list is the rail's projects
/// at that moment, the hub left out.
@MainActor
final class CoordinatorLauncher {
    /// What the launcher works with.
    struct Dependencies {
        var store: any SettingsStore
        var inspector: any CoordinatorHubFolderInspecting
        var defaultHub: CoordinatorDefaultHubLocator
        var opener: any ProjectFolderOpening
        var templates: any HubTemplateWriting
        /// Shows the project from outside a view (no presenter): `ProjectWindowRouter.placeFromSystem`.
        var placeFromSystem: @MainActor (URL) -> Void
        /// Starts the coordinator in the open workspace of the hub with the line; `false` while it has no workspace.
        var startSession: @MainActor (URL, String) -> Bool
        /// Shows the notice in the hub's workspace banner (called right after `startSession` succeeded).
        var showNotice: @MainActor (URL, CoordinatorHubNotice) -> Void
        /// The rail's projects, in rail order.
        var openProjectURLs: @MainActor () -> [URL]
        var logger: Logger
    }

    private let dependencies: Dependencies
    /// The hub of the latest launch, while its workspace did not exist yet (at most one).
    private var pendingHubs: Set<URL> = []
    /// The latest launch's notice, shown once when its coordinator starts.
    private var pendingNotice: CoordinatorHubNotice?
    /// Set while a launch checks or writes, so a second trigger meanwhile does nothing.
    private(set) var isLaunching = false
    /// Called once a launch has stored its hub folder (Send to Coordinator…'s menus follow it, G9).
    var onHubStored: (@MainActor () -> Void)?

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    /// The whole flow above. `presenter`: the calling view's (a new window can open); `nil` from outside a view.
    /// `errors`: the calling window's banner; `nil`: the Welcome banner. `folder`: the folder picked in the
    /// introduction's Change… (HUBINTRO), used as a stored folder would be; `nil`: the stored one. Returns whether the
    /// hub was opened (`false`: an error was reported, or another launch was running).
    @discardableResult
    func launch(
        presenter: (any ProjectPresenting)?, errors: WorkspaceErrorReporter?, folder: URL? = nil
    ) async -> Bool {
        guard !isLaunching else {
            return false
        }
        isLaunching = true
        defer { isLaunching = false }
        pendingHubs.removeAll() // Only the latest request waits; an older one must not start on a later plain open.
        pendingNotice = nil
        guard let project = await hubProject(errors: errors, choice: folder) else {
            pendingNotice = nil
            return false
        }
        dependencies.store.set(project.url.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        onHubStored?()
        if let presenter {
            presenter.present(project)
        } else {
            dependencies.placeFromSystem(project.url)
        }
        start(project.url)
        return true
    }

    /// The folder a launch would open, without creating or writing anything (the introduction shows it): the chosen
    /// or stored folder when it may be the hub, else the default hub; `nil` when there is none (no Documents folder).
    func plannedHubFolder(choice: URL? = nil) async -> URL? {
        let stored = folderPath(choice: choice)
        if !stored.isEmpty {
            let folder = URL(filePath: stored, directoryHint: .isDirectory)
            switch await dependencies.inspector.state(of: folder) {
            case .hub, .emptyCanBecomeHub: return folder
            case .projectNotHub, .missing: break
            }
        }
        return await dependencies.defaultHub.plannedFolder()
    }

    /// The registry made the workspace of `url`: a pending coordinator starts there.
    func workspaceCreated(_ url: URL) {
        guard pendingHubs.contains(url) else {
            return
        }
        start(url)
    }

    /// The validated hub, set up: `nil` after reporting an error (nothing stored).
    private func hubProject(errors: WorkspaceErrorReporter?, choice: URL?) async -> Project? {
        do throws(HubTemplateError) {
            let folder = try await hubFolder(choice: choice)
            guard let project = await dependencies.opener.open(folder, reportingTo: errors) else {
                return nil // The error is shown.
            }
            if await dependencies.templates.needsSetup(project.url) {
                _ = try await dependencies.templates.writeTemplate(into: project.url)
            }
            return project
        } catch {
            dependencies.logger.error("Coordinator hub setup failed")
            if let errors {
                errors.report(error)
            } else {
                dependencies.opener.report(.hubTemplate(error))
            }
            return nil
        }
    }

    /// The chosen (else stored) folder when it may be the hub, else the default hub (with a notice naming that folder).
    private func hubFolder(choice: URL?) async throws(HubTemplateError) -> URL {
        let stored = folderPath(choice: choice)
        let storedFolder = URL(filePath: stored, directoryHint: .isDirectory)
        var state: CoordinatorHubFolderState?
        if !stored.isEmpty {
            state = await dependencies.inspector.state(of: storedFolder)
        }
        switch state {
        case .hub, .emptyCanBecomeHub:
            return storedFolder
        case .projectNotHub, .missing, nil:
            let hub = try await dependencies.defaultHub.folder()
            let hubPath = hub.path(percentEncoded: false)
            if state == .projectNotHub {
                pendingNotice = .storedFolderIsProject(path: stored, hub: hubPath)
            } else if state == .missing {
                pendingNotice = .storedFolderMissing(path: stored, hub: hubPath)
            }
            return hub
        }
    }

    /// The chosen folder's path, else the stored one (empty: none).
    private func folderPath(choice: URL?) -> String {
        choice?.path(percentEncoded: false) ?? dependencies.store.value(for: AppSettings.aiCoordinatorFolder)
    }

    private func start(_ hub: URL) {
        let line = CoordinatorHub.line(hub: hub, openProjects: dependencies.openProjectURLs())
        guard dependencies.startSession(hub, line) else {
            pendingHubs.insert(hub)
            return
        }
        pendingHubs.remove(hub)
        if let notice = pendingNotice {
            pendingNotice = nil
            dependencies.showNotice(hub, notice)
        }
    }
}
