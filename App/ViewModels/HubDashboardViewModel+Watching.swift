import CoreKit
import Foundation

/// Reading and watching (HUBV2): while at least one panel is visible the files are read, and read again after every
/// change the watcher reports in the hub folder or a listed project's `docs/slp/` (debounced by the watcher,
/// `Timing.hubDashboardRefreshDebounce`). One read at a time: a change during a read reads once more after it.
extension HubDashboardViewModel {
    /// A panel came on screen: the first one starts reading and watching, and counts as a visible board.
    func panelAppeared() {
        visiblePanels += 1
        guard visiblePanels == 1 else {
            return
        }
        dependencies.boardAppeared()
        read()
    }

    /// A panel left the screen; the last one stops watching. Never below zero.
    func panelDisappeared() {
        guard visiblePanels > 0 else {
            return
        }
        visiblePanels -= 1
        guard visiblePanels == 0 else {
            return
        }
        dependencies.boardDisappeared()
        readTask?.cancel()
        readTask = nil
        stopWatching()
    }

    /// The footer's Refresh: reads now (and watches again after a failure).
    func refresh() {
        watchFailed = false
        stopWatching()
        read()
    }

    /// Reads the hub's files now, or once more after the read in flight.
    func read() {
        guard readTask == nil else {
            readAgain = true
            return
        }
        guard let hub else {
            sources = nil
            return
        }
        isReading = true
        readTask = Task { [weak self, reader = dependencies.reader] in
            let sources = await reader.read(hub: hub)
            let roots = await reader.watchRoots(for: sources)
            self?.finishRead(sources, roots: roots, hub: hub)
        }
    }

    private func finishRead(_ sources: HubDashboardSources, roots: [URL], hub: URL) {
        readTask = nil
        isReading = false
        guard visiblePanels > 0, self.hub == hub else {
            return // Hidden, or another hub was chosen meanwhile (that change reads it).
        }
        if sources != self.sources {
            self.sources = sources
        }
        watch(roots)
        if readAgain {
            readAgain = false
            read()
        }
    }

    /// Watches exactly `roots`: new ones start, gone ones stop.
    private func watch(_ roots: [URL]) {
        let wanted = Set(roots)
        for (root, task) in watchTasks where !wanted.contains(root) {
            task.cancel()
            watchTasks[root] = nil
        }
        for root in roots where watchTasks[root] == nil && !watchFailed {
            watchTasks[root] = Task { [weak self, watcher = dependencies.watcher] in
                do throws(FileSystemError) {
                    let events = try await watcher.events(for: root, debounce: Timing.hubDashboardRefreshDebounce)
                    for await _ in events {
                        self?.read()
                    }
                } catch {
                    self?.watchDidFail()
                }
            }
        }
    }

    private func watchDidFail() {
        dependencies.logger.error("Coordinator dashboard: a folder could not be watched")
        watchFailed = true
    }

    private func stopWatching() {
        watchTasks.values.forEach { $0.cancel() }
        watchTasks = [:]
    }
}
