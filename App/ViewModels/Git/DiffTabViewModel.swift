import CoreKit
import EditorKit
import Foundation
import Observation

/// One diff tab: which file and side it shows, its content, and keeping that content fresh.
///
/// Each load runs off the main thread under a new generation; only the latest generation may change the content, so a
/// slow old result never replaces a newer one. A refresh is debounced by `Timing.fileEventDebounce`, and a tab not on
/// screen only remembers that it is stale until it is shown. An unchanged result leaves the view alone. `cancel()`
/// (the tab closed) stops everything.
@MainActor
@Observable
final class DiffTabViewModel {
    private(set) var key: DiffTabKey
    let url: URL
    private(set) var content = DiffContent.loading

    /// The view's side: document, scroll position, focus and find requests.
    @ObservationIgnored let handle = DiffViewHandle()
    /// Whether the tab is on screen (set by `EditorTabsViewModel`).
    @ObservationIgnored var isActive = false
    /// Runs the header's chip.
    @ObservationIgnored var onChip: (@MainActor (DiffChipAction, GitRepositoryPath) -> Void)?
    /// Runs a hunk header's action (`+Hunks`): the action, the hunk as shown, the file's name.
    @ObservationIgnored var onHunk: (@MainActor (GitHunkAction, GitHunkSelection, String) -> Void)?

    @ObservationIgnored private let loader: DiffTabLoader
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var debounceTask: Task<Void, Never>?
    @ObservationIgnored private var isStale = true
    @ObservationIgnored private var isCancelled = false

    init(key: DiffTabKey, url: URL, loader: DiffTabLoader) {
        self.key = key
        self.url = url
        self.loader = loader
    }

    /// The repository the diff is read in (remembered with the tab, DIFFRESTORE).
    var repository: URL {
        loader.repository
    }

    var chip: DiffChipAction? {
        switch content.body {
        case .loading, .noChanges, .failed: key.side == .conflicted ? .markResolved : nil
        default: DiffChipAction(side: key.side)
        }
    }

    /// The conflict regions the chip's tooltip names: Mark resolved while some remain (UX2-42). The chip stays enabled
    /// and the click asks first (review B-m7, `GitChangesViewModel+MarkResolved`, the same rule as the row's action).
    var conflictsBeforeMarking: Int? {
        chip == .markResolved && content.remainingConflicts > 0 ? content.remainingConflicts : nil
    }

    /// The tab was shown: loads when it has never loaded or went stale meanwhile.
    func showed() async {
        guard isStale else {
            return
        }
        await reload()
    }

    /// Loads now, replacing any load under way. Returns when this load is applied or superseded.
    func reload() async {
        guard !isCancelled else {
            return
        }
        debounceTask?.cancel()
        isStale = false
        generation += 1
        let current = generation
        loadTask?.cancel()
        let task = Task.detached { [loader, key, url, content] () -> DiffContent? in
            let loaded = await loader.load(key, url: url)
            return loaded == content ? nil : loaded // Compared here: a large diff is not walked on the main thread.
        }
        let applying = Task { [weak self] in
            let loaded = await withTaskCancellationHandler {
                await task.value
            } onCancel: {
                task.cancel()
            }
            self?.apply(loaded, generation: current)
        }
        loadTask = applying
        await applying.value
    }

    /// Whether the tab's file exists in the worktree.
    func fileExists() async -> Bool {
        await loader.fileExists(url)
    }

    /// The content may have changed. A tab on screen reloads after the debounce; others wait until they are shown.
    func requestRefresh() {
        guard !isCancelled else {
            return
        }
        isStale = true
        guard isActive else {
            return
        }
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            // `try?`: a cancelled debounce is the point, not a failure; the check below stops it.
            try? await Task.sleep(for: Timing.fileEventDebounce)
            guard !Task.isCancelled else { return }
            await self?.reload()
        }
    }

    /// The file moved to another side (Stage file and the like): shows that side at once.
    func retarget(to side: DiffTabSide, originalPath: GitRepositoryPath?) {
        key = DiffTabKey(path: key.path, originalPath: originalPath, side: side)
        isStale = true
        if isActive {
            Task { await reload() }
        }
    }

    /// The tab closed: no load may finish into it.
    func cancel() {
        isCancelled = true
        generation += 1
        debounceTask?.cancel()
        loadTask?.cancel()
    }

    func performChip() {
        if let chip {
            onChip?(chip, key.path)
        }
    }

    /// Waits for the debounce and the load under way (tests).
    func waitUntilIdle() async {
        await debounceTask?.value
        await loadTask?.value
    }

    private func apply(_ loaded: DiffContent?, generation applied: Int) {
        guard applied == generation, !isCancelled, let loaded else {
            return
        }
        content = loaded
        handle.document = loaded.document
    }
}
