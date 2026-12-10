import CoreKit
import Foundation
import Observation

/// The coordinator's first-launch introduction (HUBINTRO, changing S53's "no question"): Window → Coordinator, its
/// shortcut and the rail's tile come here. Until the coordinator was started from the introduction once
/// (`AppSettings.coordinatorIntroduced`), a trigger shows the sheet (`request`) and starts nothing: it says what the
/// coordinator is and which hub folder Start opens (created if missing). Start runs `CoordinatorLauncher`'s flow with
/// the folder shown and, once the hub opened, sets the flag; Cancel (or Esc) starts and writes nothing, so no folder
/// is made. Change… picks another folder as Settings' Choose… does (a project is turned down) and keeps it in the
/// request only: it is stored by the launch. After the first start a trigger launches at once. Also the tile's state
/// (`tileState`), from the coordinator's tab.
@MainActor
@Observable
final class CoordinatorIntroViewModel {
    /// What the introduction works with.
    struct Dependencies {
        var store: any SettingsStore
        /// `CoordinatorLauncher.launch`: whether the hub opened.
        var launch: @MainActor ((any ProjectPresenting)?, WorkspaceErrorReporter?, URL?) async -> Bool
        /// `CoordinatorLauncher.plannedHubFolder`: never creates or writes.
        var plannedHub: @MainActor (URL?) async -> URL?
        /// Settings' chooser (`CoordinatorFolderChooser.pickFolder`); `nil`: cancelled.
        var chooseFolder: @MainActor () async -> URL?
        /// The project shown in the frontmost project window, for a trigger from outside one; `nil`: none.
        var currentProject: @MainActor () -> URL?
        /// The coordinator tab's state in the open workspace of that hub folder
        /// (`TerminalTabsViewModel.coordinatorTileState`).
        var tileState: @MainActor (URL) -> CoordinatorTileState
        /// Whether a trigger may do anything: `false` while the launch's Terms & Conditions are not accepted (TERMS),
        /// so neither the introduction nor the coordinator appears before them.
        var isAllowed: @MainActor () -> Bool = { true }
    }

    /// The introduction on screen; `nil` while none is.
    private(set) var request: CoordinatorIntroRequest?
    /// The stored hub folder, its symlinks resolved by `refreshHubFolder`, so the tile never shows the hub used before
    /// it (HUBICON); `nil`: none stored.
    private(set) var hubFolder: URL?
    @ObservationIgnored private let dependencies: Dependencies
    /// The trigger's window, kept for Start.
    @ObservationIgnored private var presenter: (any ProjectPresenting)?
    @ObservationIgnored private var errors: WorkspaceErrorReporter?

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
        let path = dependencies.store.value(for: AppSettings.aiCoordinatorFolder)
        hubFolder = path.isEmpty ? nil : URL(filePath: path, directoryHint: .isDirectory)
    }

    /// What the tile shows of the coordinator.
    var tileState: CoordinatorTileState {
        hubFolder.map(dependencies.tileState) ?? .none
    }

    /// Reads the stored hub folder again (at launch, and when Settings or the launcher stored one).
    func refreshHubFolder() async {
        let path = dependencies.store.value(for: AppSettings.aiCoordinatorFolder)
        let folder = path.isEmpty
            ? nil : await CoordinatorFolderResolver.resolved(URL(filePath: path, directoryHint: .isDirectory))
        guard path == dependencies.store.value(for: AppSettings.aiCoordinatorFolder), folder != hubFolder else {
            return // Stored again meanwhile (that change reads it), or the same folder.
        }
        hubFolder = folder
    }

    /// Whether a trigger launches at once.
    var isIntroduced: Bool {
        dependencies.store.value(for: AppSettings.coordinatorIntroduced)
    }

    /// The tile, the menu item or its key. `project`: the triggering window's project (`nil`: outside a project
    /// window: the frontmost one's, else the Welcome window). Returns where the introduction shows; `nil` when it
    /// launched instead (or one is already shown, or the terms are not accepted yet).
    @discardableResult
    func trigger(
        presenter: (any ProjectPresenting)?, errors: WorkspaceErrorReporter?, from project: URL?
    ) async -> CoordinatorIntroRequest.Window? {
        guard dependencies.isAllowed() else {
            return nil
        }
        guard !isIntroduced else {
            _ = await dependencies.launch(presenter, errors, nil)
            return nil
        }
        guard request == nil else {
            return nil
        }
        let window: CoordinatorIntroRequest.Window = (project ?? dependencies.currentProject()).map { .project($0) }
            ?? .welcome
        let folder = await dependencies.plannedHub(nil)
        guard request == nil else {
            return nil // Another trigger won the wait.
        }
        self.presenter = presenter
        self.errors = errors
        request = CoordinatorIntroRequest(window: window, folder: folder)
        return window
    }

    /// Start: closes the sheet, launches with the folder shown, and remembers the introduction once the hub opened.
    func start() async {
        guard let request else {
            return
        }
        let (presenter, errors) = (presenter, errors)
        close()
        if await dependencies.launch(presenter, errors, request.isChosen ? request.folder : nil) {
            dependencies.store.set(true, for: AppSettings.coordinatorIntroduced)
        }
    }

    /// Cancel, Esc or the sheet going away: nothing starts, nothing is written.
    func cancel() {
        close()
    }

    /// Change…: another hub folder for this introduction (kept only in the request until Start).
    func changeFolder() async {
        guard request != nil, let folder = await dependencies.chooseFolder(), request != nil else {
            return
        }
        request?.folder = folder
        request?.isChosen = true
    }

    private func close() {
        request = nil
        presenter = nil
        errors = nil
    }
}
