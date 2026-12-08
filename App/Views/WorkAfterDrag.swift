import Foundation

/// Work a drop asked for (a copy into the tree, files to open), held until the drag is over: it starts at the end of
/// the
/// drag, or `Timing.treeDropSettle` after the drop when no end is reported. Not earlier: an editor tab that opened
/// while
/// AppKit was still finishing the drag sometimes left Kite dead with a corrupted heap (ADR 2026-12-08
/// files-dropped-on-the-tree-are-copied).
@MainActor
final class WorkAfterDrag {
    private var pending: (@MainActor () -> Void)?
    private var settling: Task<Void, Never>?

    /// `performDragOperation`: keeps `work`.
    func hold(_ work: @escaping @MainActor () -> Void) {
        pending = work
    }

    /// `concludeDragOperation`: the end of the drag should follow; without it the work starts after the settle time.
    func dropConcluded() {
        settling = Task {
            do {
                try await Task.sleep(for: Timing.treeDropSettle)
            } catch {
                return // The end of the drag came first.
            }
            dragEnded()
        }
    }

    /// `draggingEnded`: the held work starts, once.
    func dragEnded() {
        settling?.cancel()
        settling = nil
        let work = pending
        pending = nil
        work?()
    }
}
