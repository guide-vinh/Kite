import Foundation

/// One working tree of a repository, as `git worktree list --porcelain -z` reports it.
public struct GitWorktree: Sendable, Equatable {
    /// The worktree's folder (for a bare repository's main entry: the bare repository folder).
    public var path: URL
    /// The commit checked out; `nil` for a bare entry and for a branch without commits.
    public var head: GitCommitID?
    /// Short branch name (without `refs/heads/`); `nil` when detached or bare.
    public var branch: String?
    /// The first entry git lists: the main worktree (or the bare repository).
    public var isMain: Bool
    public var isBare: Bool
    public var isDetached: Bool
    /// `nil` when not locked or locked without a reason; see `isLocked`.
    public var lockReason: String?
    public var isLocked: Bool
    /// Why git could prune this entry (its folder is gone); `nil` when not prunable or no reason was given.
    public var prunableReason: String?
    public var isPrunable: Bool

    public init(
        path: URL,
        head: GitCommitID?,
        branch: String?,
        isMain: Bool,
        isBare: Bool = false,
        isDetached: Bool = false,
        lockReason: String? = nil,
        isLocked: Bool = false,
        prunableReason: String? = nil,
        isPrunable: Bool = false
    ) {
        self.path = path
        self.head = head
        self.branch = branch
        self.isMain = isMain
        self.isBare = isBare
        self.isDetached = isDetached
        self.lockReason = lockReason
        self.isLocked = isLocked
        self.prunableReason = prunableReason
        self.isPrunable = isPrunable
    }
}
