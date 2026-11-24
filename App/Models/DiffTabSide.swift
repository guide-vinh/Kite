import CoreKit

/// Which of a file's changes a diff tab shows. A staged row shows the index against HEAD; an unstaged row the worktree
/// against the index; a conflicted row the working file with its markers; a "This session" row the session's
/// baseline tree against the latest snapshot of now (FR-GIT-24, read-only).
enum DiffTabSide: Sendable, Hashable {
    case unstaged
    case staged
    case untracked
    case conflicted
    case session(SessionDiffTrees)

    init(section: GitSectionKind) {
        switch section {
        case .staged: self = .staged
        case .unstaged: self = .unstaged
        case .untracked: self = .untracked
        case .conflicted: self = .conflicted
        }
    }

    /// The service's source; `nil` for a conflict, which git has no patch for.
    var source: GitDiffSource? {
        switch self {
        case .unstaged: .unstaged
        case .staged: .staged
        case .untracked: .untracked
        case .conflicted: nil
        case let .session(trees): trees.source
        }
    }

    /// Whether this is a session diff (read-only: no chip; it does not follow the status).
    var isSession: Bool {
        if case .session = self {
            return true
        }
        return false
    }

    /// The side a file goes to next once it left this one, in order of preference.
    fileprivate var followOrder: [DiffTabSide] {
        switch self {
        case .staged: [.unstaged, .untracked, .conflicted]
        case .unstaged, .untracked, .conflicted: [.staged, .unstaged, .untracked, .conflicted]
        case .session: []
        }
    }

    /// Where a tab on this side goes when the status lists the file on `available`: it stays while its side has the
    /// file; otherwise it follows the file (Stage file, Unstage file, Mark resolved). `nil`: nothing remains on any
    /// side, so the tab stays and shows "No changes". A session diff always stays: it compares snapshots, not sides.
    func following(available: Set<DiffTabSide>) -> DiffTabSide? {
        if available.contains(self) || isSession {
            return self
        }
        return followOrder.first(where: available.contains)
    }
}
