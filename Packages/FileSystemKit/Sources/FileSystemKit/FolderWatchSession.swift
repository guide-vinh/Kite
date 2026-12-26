import CoreKit
import Dispatch
import Foundation
import os
import System

/// The folders of one watch, their sources and the debounce of their changes.
///
/// The actor's executor is the serial queue the sources report on, so opening a folder never blocks a caller, and no
/// change of a dropped folder is reported.
actor FolderWatchSession {
    private let queue: DispatchSerialQueue
    private let budget: FolderWatchBudget
    private let clock: any DebounceClock
    private let output: AsyncStream<Set<URL>>.Continuation
    private let logger: Logger

    private var sources: [URL: FolderSource] = [:]
    private var pending: Set<URL> = []
    private var firstPendingTime: ContinuousClock.Instant?
    private var flushTask: Task<Void, Never>?
    private var isStopped = false

    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    init(
        queue: DispatchSerialQueue,
        budget: FolderWatchBudget,
        clock: any DebounceClock,
        output: AsyncStream<Set<URL>>.Continuation,
        logger: Logger
    ) {
        self.queue = queue
        self.budget = budget
        self.clock = clock
        self.output = output
        self.logger = logger
    }

    /// Watches exactly `folders` (as many of the first ones as the budget allows, the first one always).
    func update(_ folders: [URL]) {
        guard !isStopped else { return }
        let wanted = folders.prefix(max(budget.limit, 1))
        let kept = Set(wanted)
        for folder in Array(sources.keys) where !kept.contains(folder) {
            drop(folder)
        }
        pending.formIntersection(folders)
        for folder in wanted where sources[folder] == nil {
            guard !Task.isCancelled else { return }
            open(folder, always: folder == folders.first)
        }
    }

    /// Drops every folder (their descriptors are closed on the queue) and ends the output.
    func stop() {
        guard !isStopped else { return }
        isStopped = true
        for folder in Array(sources.keys) {
            drop(folder)
        }
        flushTask?.cancel()
        flushTask = nil
        pending = []
        output.finish()
    }

    private func open(_ folder: URL, always: Bool) {
        guard budget.take(always: always) else { return }
        do throws(Errno) {
            sources[folder] = try FolderSource(folder, queue: queue) { [weak self] isGone in
                self?.assumeIsolated { $0.changed(folder, isGone: isGone) }
            }
        } catch {
            budget.giveBack()
            let path = folder.path(percentEncoded: false)
            logger.debug("Folder not watched directly (\(error.rawValue)): \(path, privacy: .private)")
        }
    }

    private func drop(_ folder: URL) {
        guard sources.removeValue(forKey: folder) != nil else { return }
        budget.giveBack()
    }

    /// A folder that is gone is dropped with every watched folder inside it (their sources would follow the moved
    /// folders), so that the next `update` opens whatever is at those paths then.
    private func changed(_ folder: URL, isGone: Bool) {
        guard sources[folder] != nil else { return }
        if isGone {
            let components = folder.pathComponents
            for candidate in Array(sources.keys) where candidate.pathComponents.starts(with: components) {
                drop(candidate)
            }
        }
        pending.insert(folder)
        scheduleFlush()
    }

    /// `FileSystemTiming.folderWatchDebounce` after the last change, no later than `folderWatchMaxDelay` after the
    /// first pending one.
    private func scheduleFlush() {
        let now = clock.now
        let first = firstPendingTime ?? now
        firstPendingTime = first
        let deadline = min(now + FileSystemTiming.folderWatchDebounce, first + FileSystemTiming.folderWatchMaxDelay)
        flushTask?.cancel()
        flushTask = Task { [clock] in
            do {
                try await clock.sleep(until: deadline)
            } catch {
                // Cancelled: a newer change rescheduled the flush, or the session stopped.
                return
            }
            guard !Task.isCancelled else { return }
            self.flush()
        }
    }

    private func flush() {
        let changed = pending
        pending = []
        firstPendingTime = nil
        flushTask = nil
        guard !changed.isEmpty else { return }
        output.yield(changed)
    }
}
