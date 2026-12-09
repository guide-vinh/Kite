import CoreKit

/// The status the Changes panel shows at once when one plain row is staged or unstaged (UX1-09), before git has run:
/// the row is already on its new side. Pure; the refresh after the operation replaces it with what git really says.
///
/// "Plain" is the case whose result is certain: one path, listed once, an ordinary file (no submodule, rename, copy or
/// conflict) whose other side is unchanged. Anything else gets `nil` and keeps the status-first path
/// (`GitChangesPlan`), as do multi-row operations, Stage / Unstage All, Mark resolved and discards.
enum GitOptimisticMove {
    /// The worktree or index states that move to the other side unchanged.
    private static let movableStates: Set<GitFileStatus> = [.modified, .deleted, .typeChanged]
    /// Git lists an untracked folder (a nested repository) with a trailing slash.
    private static let folderSuffix = UInt8(ascii: "/")

    /// `status` with the operation's row moved, or `nil` when the operation is not a single plain row.
    static func status(after operation: GitChangesOperation, in status: GitRepositoryStatus) -> GitRepositoryStatus? {
        let path: GitRepositoryPath
        let isStage: Bool
        switch operation {
        case let .stage(paths) where paths.count == 1: (path, isStage) = (paths[0], true)
        case let .unstage(paths) where paths.count == 1: (path, isStage) = (paths[0], false)
        default: return nil
        }
        var changes = status.status.changes
        let matching = changes.indices.filter { changes[$0].pathBytes == path.bytes }
        guard matching.count == 1, let index = matching.first, path.bytes.last != folderSuffix else {
            return nil
        }
        let original = changes[index]
        guard !original.isSubmodule, let moved = isStage ? staged(original) : unstaged(original) else {
            return nil
        }
        changes.remove(at: index)
        changes.insert(moved, at: insertionIndex(of: moved, in: changes))
        var result = status
        result.status.changes = changes
        return result
    }

    /// An unstaged plain change, or an untracked file, as git lists it once staged.
    private static func staged(_ change: GitFileChange) -> GitFileChange? {
        var moved = change
        switch change.kind {
        case .ordinary where change.indexStatus == .unmodified && movableStates.contains(change.worktreeStatus):
            moved.indexStatus = change.worktreeStatus
        case .untracked:
            moved.kind = .ordinary
            moved.indexStatus = .added
        default:
            return nil
        }
        moved.worktreeStatus = .unmodified
        return moved
    }

    /// A staged plain change as git lists it once unstaged; a staged new file becomes untracked again.
    private static func unstaged(_ change: GitFileChange) -> GitFileChange? {
        guard change.kind == .ordinary, change.worktreeStatus == .unmodified else {
            return nil
        }
        var moved = change
        if change.indexStatus == .added {
            moved.kind = .untracked
            moved.indexStatus = .untracked
            moved.worktreeStatus = .untracked
            return moved
        }
        guard movableStates.contains(change.indexStatus) else {
            return nil
        }
        moved.worktreeStatus = change.indexStatus
        moved.indexStatus = .unmodified
        return moved
    }

    /// Where git would list `change`: tracked entries come first and untracked ones after them, each group in path
    /// byte order. Keeps the row where the refresh will put it, so the reconcile does not move it again.
    private static func insertionIndex(of change: GitFileChange, in changes: [GitFileChange]) -> Int {
        let group = Group(change.kind)
        if let index = changes.firstIndex(where: { other in
            let otherGroup = Group(other.kind)
            return otherGroup > group
                || (otherGroup == group && change.pathBytes.lexicographicallyPrecedes(other.pathBytes))
        }) {
            return index
        }
        return changes.endIndex
    }

    /// Git's order of entry kinds in `status --porcelain=v2`: tracked (ordinary, renamed, unmerged), untracked,
    /// ignored.
    private enum Group: Int, Comparable {
        case tracked
        case untracked
        case ignored

        init(_ kind: GitChangeKind) {
            switch kind {
            case .ordinary, .renamedOrCopied, .unmerged: self = .tracked
            case .untracked: self = .untracked
            case .ignored: self = .ignored
            }
        }

        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }
}
