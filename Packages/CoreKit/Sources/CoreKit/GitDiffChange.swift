/// What happened to the file in one diff.
public enum GitDiffChange: Sendable, Equatable {
    case added
    case deleted
    case modified
    case renamed
    case copied
    case typeChanged
}
