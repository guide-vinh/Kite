import CoreKit
import Foundation
import Observation
import os

/// The lifecycle of a workspace's Quick Open index (`FileIndexing`, built by `SearchServices.makeFileIndex`).
///
/// The workspace installs the index once the tree's first listing is done and git is known, then asks for rebuilds
/// (start, a tree toggle change) and forwards every file system event. Every rebuild and update runs in a `.utility`
/// task, one after another in request order, so the main actor only awaits; failures go to the window's error
/// banner. Quick Open reads `isReady` ("Indexing…" until the first rebuild finished), `failure` (the latest rebuild
/// failed: its error instead of "Indexing…", and `retryIfFailed()` when the card is shown again) and `revision`
/// (bumped after each rebuild or update, so a shown query is searched again).
@MainActor
@Observable
final class ProjectIndexController {
    /// A rebuild finished successfully at least once.
    private(set) var isReady = false
    /// The error of the latest rebuild when it failed (not cancelled); cleared when a rebuild is requested.
    private(set) var failure: SearchError?
    /// Bumped after every finished rebuild or update.
    private(set) var revision = 0

    /// The installed index; `nil` until `install(_:)`.
    @ObservationIgnored private(set) var index: (any FileIndexing)?
    /// The options of the latest rebuild request.
    @ObservationIgnored private(set) var options: FileIndexOptions?
    @ObservationIgnored private let root: URL
    @ObservationIgnored private let errors: WorkspaceErrorReporter
    @ObservationIgnored private let logger: Logger
    /// The latest queued work; the next one waits for it, so updates apply in request order.
    @ObservationIgnored private var lastWork: Task<Void, Never>?

    /// Called on the main actor after each finished rebuild or update (Quick Open searches again).
    @ObservationIgnored var onChange: (@MainActor () -> Void)?

    init(root: URL, errors: WorkspaceErrorReporter, logger: Logger) {
        self.root = root
        self.errors = errors
        self.logger = logger
    }

    /// Whether an index is installed.
    var isInstalled: Bool {
        index != nil
    }

    /// Installs the workspace's one index (later calls are ignored).
    func install(_ index: any FileIndexing) {
        guard self.index == nil else { return }
        self.index = index
    }

    /// Rebuilds the index with `options` (after the queued work). Does nothing before `install(_:)`. Returns the
    /// task (awaited by tests).
    @discardableResult
    func rebuild(options: FileIndexOptions) -> Task<Void, Never> {
        self.options = options
        failure = nil
        return enqueue { [root] index throws(SearchError) in
            try await index.rebuild(root: root, options: options)
        } succeeded: { [weak self] in
            self?.isReady = true
        } failed: { [weak self] error in
            self?.failure = error
        }
    }

    /// Rebuilds with the latest options if the latest rebuild failed (Quick Open shown again); otherwise does
    /// nothing and returns `nil`. Returns the task (awaited by tests).
    @discardableResult
    func retryIfFailed() -> Task<Void, Never>? {
        guard failure != nil, let options else {
            return nil
        }
        return rebuild(options: options)
    }

    /// Forwards a file system event to the index (after the queued work). Returns the task (awaited by tests).
    @discardableResult
    func apply(_ event: FileChangeEvent) -> Task<Void, Never> {
        enqueue { index throws(SearchError) in
            try await index.apply(event)
        } succeeded: {} failed: { _ in }
    }

    /// The best `limit` entries for `query`; none before an index is installed.
    func search(_ query: String, limit: Int) async -> [FuzzyMatch] {
        guard let index else { return [] }
        return await index.search(query, limit: limit)
    }

    /// Waits for every queued rebuild and update (tests).
    func waitUntilIdle() async {
        while let work = lastWork {
            await work.value
            if lastWork == work {
                return
            }
        }
    }

    private func enqueue(
        _ work: @escaping @Sendable (any FileIndexing) async throws(SearchError) -> Void,
        succeeded: @escaping @MainActor () -> Void,
        failed: @escaping @MainActor (SearchError) -> Void
    ) -> Task<Void, Never> {
        guard let index else { return Task {} }
        let previous = lastWork
        let task = Task(priority: .utility) { [weak self] in
            await previous?.value
            do throws(SearchError) {
                try await work(index)
                succeeded()
                self?.finished()
            } catch {
                self?.failed(error, then: failed)
            }
        }
        lastWork = task
        return task
    }

    private func finished() {
        revision += 1
        onChange?()
    }

    private func failed(_ error: SearchError, then record: @MainActor (SearchError) -> Void) {
        if case .cancelled = error {
            return // A newer rebuild replaced it; nothing to report.
        }
        logger.error("Quick Open index update failed")
        errors.report(error)
        record(error)
    }
}
