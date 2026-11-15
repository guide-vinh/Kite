import CoreKit
import Foundation

/// The user's clicks while an optimistic move holds (`GitOptimisticHold`, review C-m2 and C-m3). The moved row is on
/// its new side before git has run: its diff would read that side too early, so a click on it opens the diff when git
/// ends. A click on another row opens at once, and a failed move leaves that click's selection alone.
extension GitChangesViewModel {
    /// Opens `row`'s diff now, or, for the file the move holds, once git has run.
    func openDiff(of row: GitChangeRow, in root: URL, pinned: Bool) {
        if optimisticHold?.path == row.repositoryPath {
            optimisticHold?.deferredOpen = row.rowID
            optimisticHold?.deferredPinned = pinned
            return
        }
        onOpenDiff?(row, root, pinned)
    }

    /// The move's row was shown on its new side (`selection` is what the move left).
    func beginOptimisticHold(of operation: GitChangesOperation) {
        guard let path = operation.singlePath else { return }
        optimisticHold = GitOptimisticHold(path: path, selectionShown: selection)
    }

    /// Git returned. Returns the hold, and whether the selection is still the one the move left.
    func endOptimisticHold() -> (hold: GitOptimisticHold?, isSelectionUntouched: Bool) {
        let hold = optimisticHold
        optimisticHold = nil
        return (hold, hold.map { $0.selectionShown == selection } ?? true)
    }

    /// A click on the moved row during the hold: its diff opens now that git has run, if that row is still the
    /// selection (after a failure it is gone, and the click opens nothing).
    func openDeferredDiff(of hold: GitOptimisticHold?) {
        guard let id = hold?.deferredOpen, selection == [id], let row = selectedRows.first,
              let root = presentation?.repositoryRoot
        else {
            return
        }
        onOpenDiff?(row, root, hold?.deferredPinned ?? false)
    }
}

private extension GitChangesOperation {
    /// The one path of a single row's stage or unstage, the only operations that move a row optimistically.
    var singlePath: GitRepositoryPath? {
        switch self {
        case let .stage(paths) where paths.count == 1, let .unstage(paths) where paths.count == 1: paths.first
        default: nil
        }
    }
}
