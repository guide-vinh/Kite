/// How a path differs between two snapshots (the `git diff-tree --name-status` letters). A submodule whose commit
/// changed is `.modified`.
public enum GitSessionChangeKind: Sendable, Equatable {
    case added
    case modified
    case deleted
    case renamed
    case copied
    /// The file type changed (e.g. a regular file became a symlink).
    case typeChanged
}
