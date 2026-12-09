import CoreKit

/// The lines a discard loses, from the unstaged diff (git spec §5).
struct GitDiscardCounts: Sendable, Equatable {
    let added: Int
    let removed: Int

    init(added: Int, removed: Int) {
        self.added = added
        self.removed = removed
    }

    /// `nil` when the diff has no line counts to state: binary, too large, a mode change, or nothing to show.
    init?(result: GitDiffResult) {
        guard case let .diff(diff) = result, !diff.isBinary else {
            return nil
        }
        let lines = diff.hunks.flatMap(\.lines)
        let added = lines.count { $0.kind == .addition }
        let removed = lines.count { $0.kind == .deletion }
        guard added + removed > 0 else {
            return nil
        }
        self.init(added: added, removed: removed)
    }
}
