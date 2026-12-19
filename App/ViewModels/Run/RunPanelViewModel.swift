import CoreKit
import Foundation
import Observation
import os

/// The Run segment of one workspace (step 47, FR-RUN-05…10): the project's tasks, detected off the main actor from
/// its manifests, and the problems of the latest started run (`+Run`, `+Problems`).
///
/// Tasks are detected when the segment is first shown, on its refresh button, and after a file event that changed a
/// manifest (`RunManifestProbe`), debounced by `debounce`. A run is a terminal tab of the workspace's panel typing the
/// task's line; `RunTaskTracker` reports its end, and the Problems list follows the latest started run.
@MainActor
@Observable
final class RunPanelViewModel {
    /// The latest detection; `nil` until the first one ended.
    private(set) var detection: ProjectTaskDetection?
    /// A detection is running (the first one shows the loading state; later ones keep the list).
    private(set) var isDetecting = false
    /// The latest started run; `nil` before the first. Remembered per project (`+Remember`).
    var latestRun: RunRecord? {
        didSet {
            if latestRun != oldValue {
                persistLatestRun()
            }
        }
    }

    /// The list's selected row (arrows move it, Return runs or opens it).
    var selection: RunRowID?

    @ObservationIgnored let projectRoot: URL
    @ObservationIgnored let services: RunServices
    @ObservationIgnored let terminal: TerminalTabsViewModel
    @ObservationIgnored let logger: Logger
    @ObservationIgnored let debounce: Duration
    @ObservationIgnored let integrationGrace: Duration
    /// Where the latest run is remembered (`+Remember`); `nil`: nowhere.
    @ObservationIgnored let store: (any SettingsStore)?
    /// The remembered run being brought back, not written again until its problems are resolved.
    @ObservationIgnored var restoringRunID: UUID?
    /// Gives the run's tab (by id) the keyboard after a run started: the panel shown and focused, or, for a tab in the
    /// editor area (TERMTAB), that tab activated there (`WorkspaceViewModel.focusTerminal(_:)`).
    @ObservationIgnored var showTerminal: @MainActor (UUID) -> Void = { _ in }
    /// Opens a file at a 1-based line and column (`WorkspaceViewModel.open(url:line:column:)`).
    @ObservationIgnored var openLocation: @MainActor (URL, Int, Int) -> Void = { _, _, _ in }
    /// The runs whose end is still awaited, by run id (each holds its session's callbacks).
    @ObservationIgnored var trackers: [UUID: RunTaskTracker] = [:]
    /// The latest detection, the pending manifest check and the latest output parse (awaited by tests).
    @ObservationIgnored private(set) var detectionTask: Task<Void, Never>?
    @ObservationIgnored private(set) var manifestCheck: Task<Void, Never>?
    @ObservationIgnored var parseTask: Task<Void, Never>?
    @ObservationIgnored var isWatchingTabs = false
    @ObservationIgnored private var detectionGeneration = 0
    @ObservationIgnored private var baseline: [String: RunManifestStamp] = [:]
    @ObservationIgnored private var pendingDirectories: Set<URL> = []
    @ObservationIgnored private var pendingRescan = false

    init(
        projectRoot: URL,
        services: RunServices,
        terminal: TerminalTabsViewModel,
        logger: Logger,
        store: (any SettingsStore)? = nil,
        debounce: Duration = Timing.runManifestDebounce,
        integrationGrace: Duration = Timing.runShellIntegrationGrace
    ) {
        self.projectRoot = projectRoot
        self.services = services
        self.terminal = terminal
        self.logger = logger
        self.debounce = debounce
        self.integrationGrace = integrationGrace
        self.store = store
        restoreLatestRun()
    }

    /// The tasks grouped Make / Scripts / Swift.
    var sections: [RunTaskSection] {
        RunTaskSection.sections(of: detection?.tasks ?? [])
    }

    /// The manifests that gave no tasks, each with its readable message.
    var failures: [ProjectTaskSourceFailure] {
        detection?.failures ?? []
    }

    /// Only the first detection shows the loading state; a refresh keeps the list on screen.
    var isLoading: Bool {
        detection == nil
    }

    /// No task and no failure: the empty state.
    var isEmpty: Bool {
        guard let detection else { return false }
        return detection.tasks.isEmpty && detection.failures.isEmpty
    }

    /// Whether a task can start now (the terminal's environment is ready and the window open).
    var canRun: Bool {
        terminal.canCreateTab
    }

    /// The segment appeared: the first appearance detects the tasks.
    func viewAppeared() {
        guard detection == nil, detectionTask == nil else { return }
        refresh()
    }

    /// The refresh button (and a changed manifest): detects the tasks again; a newer call wins.
    @discardableResult
    func refresh() -> Task<Void, Never> {
        detectionGeneration += 1
        let generation = detectionGeneration
        isDetecting = true
        let services = services
        let root = projectRoot
        let task = Task { [weak self] in
            let detection = await services.detector.detectTasks(in: root)
            let baseline = await services.manifests.baseline(root: root)
            guard let self, generation == detectionGeneration else { return }
            self.detection = detection
            self.baseline = baseline
            isDetecting = false
            dropStaleSelection()
        }
        detectionTask = task
        return task
    }

    /// One file event of the workspace's watcher: a folder that may hold a manifest starts the debounced check.
    /// Ignored until the segment was first shown (that detection reads everything anyway).
    func handle(_ event: FileChangeEvent) {
        guard detectionTask != nil, event.requiresRescan || !services.manifests.candidateFolders(
            of: event,
            root: projectRoot
        ).isEmpty
        else { return }
        pendingDirectories.formUnion(event.directories)
        pendingRescan = pendingRescan || event.requiresRescan
        manifestCheck?.cancel()
        let debounce = debounce
        manifestCheck = Task { [weak self] in
            do {
                try await Task.sleep(for: debounce)
            } catch {
                return // A newer event restarted the wait.
            }
            await self?.checkManifests()
        }
    }

    private func checkManifests() async {
        let event = FileChangeEvent(
            directories: pendingDirectories, gitMetadataChanged: false, requiresRescan: pendingRescan
        )
        pendingDirectories = []
        pendingRescan = false
        let changed = await services.manifests.hasChanges(event, root: projectRoot, baseline: baseline)
        if changed {
            await refresh().value
        }
    }

    private func dropStaleSelection() {
        guard case let .task(id) = selection, !(detection?.tasks.contains { $0.id == id } ?? false) else { return }
        selection = nil
    }
}
