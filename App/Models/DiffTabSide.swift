import CoreKit

/// Which of a file's changes a diff tab shows. A staged row shows the index against HEAD; an unstaged row the worktree
/// against the index; a conflicted row the working file with its markers.
enum DiffTabSide: Sendable, Hashable {
    case unstaged
    case staged
    case untracked
    case conflicted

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
        }
    }

    /// The side a file goes to next once it left this one, in order of preference.
    fileprivate var followOrder: [DiffTabSide] {
        switch self {
        case .staged: [.unstaged, .untracked, .conflicted]
        case .unstaged, .untracked, .conflicted: [.staged, .unstaged, .untracked, .conflicted]
        }
    }

    /// Where a tab on this side goes when the status lists the file on `available`: it stays while its side has the
    /// file; otherwise it follows the file (Stage file, Unstage file, Mark resolved). `nil`: nothing remains on any
    /// side, so the tab stays and shows "No changes".
    func following(available: Set<DiffTabSide>) -> DiffTabSide? {
        if available.contains(self) {
            return self
        }
        return followOrder.first(where: available.contains)
    }
}
