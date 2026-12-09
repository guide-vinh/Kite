import CoreKit
import EditorKit
import Foundation

/// The diff tab's hunk actions (HUNKS): which ones its hunks offer, and running one on hunk `index` (the parsed
/// diff's order, as `DiffViewHandle.currentHunk` and the header accessories count).
extension DiffTabViewModel {
    /// What each hunk header offers; empty when the tab shows no lines, or its side or file has no hunk actions.
    var hunkActions: [GitHunkAction] {
        GitHunkAction.actions(side: key.side, file: content.fileDiff)
    }

    var hunkCount: Int {
        content.fileDiff?.hunks.count ?? 0
    }

    func performHunk(_ action: GitHunkAction, at index: Int) {
        guard hunkActions.contains(action), let file = content.fileDiff, file.hunks.indices.contains(index),
              let request = key.request
        else { return }
        let selection = GitHunkSelection(request: request, file: file, hunk: file.hunks[index])
        onHunk?(action, selection, url.lastPathComponent)
    }

    /// The hunk keys on the hunk the keyboard acts on: Stage or Unstage, whichever the side offers, or Discard….
    func performHunkKey(_ key: DiffHunkKey) {
        guard let index = handle.currentHunk else { return }
        let actions = hunkActions
        switch key {
        case .stageOrUnstage:
            if let action = actions.first(where: { $0 != .discard }) {
                performHunk(action, at: index)
            }
        case .discard:
            performHunk(.discard, at: index)
        }
    }
}
