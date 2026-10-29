/// The state of one side (index or worktree) of a `git status` entry.
public enum GitFileStatus: Sendable, Equatable {
    case unmodified
    case modified
    case typeChanged
    case added
    case deleted
    case renamed
    case copied
    case updatedButUnmerged
    case untracked
    case ignored
}
