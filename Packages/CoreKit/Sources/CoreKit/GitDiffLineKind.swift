/// The role of one line in a hunk.
public enum GitDiffLineKind: Sendable, Equatable {
    case context
    case addition
    case deletion
}
