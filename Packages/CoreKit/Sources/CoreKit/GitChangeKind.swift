/// The record type of a `git status` entry.
public enum GitChangeKind: Sendable, Equatable {
    case ordinary
    case renamedOrCopied
    case unmerged
    case untracked
    case ignored
}
