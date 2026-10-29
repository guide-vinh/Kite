/// One entry of `git status`.
public struct GitFileChange: Sendable, Equatable {
    /// Path relative to the repository root, exactly as git reported it (UTF-8, never unquoted).
    public var path: String
    /// The source path of a rename or copy; `nil` otherwise.
    public var originalPath: String?
    /// Status of the index (staged) side.
    public var indexStatus: GitFileStatus
    /// Status of the worktree (unstaged) side.
    public var worktreeStatus: GitFileStatus
    public var kind: GitChangeKind
    public var isSubmodule: Bool

    public init(
        path: String,
        originalPath: String?,
        indexStatus: GitFileStatus,
        worktreeStatus: GitFileStatus,
        kind: GitChangeKind,
        isSubmodule: Bool
    ) {
        self.path = path
        self.originalPath = originalPath
        self.indexStatus = indexStatus
        self.worktreeStatus = worktreeStatus
        self.kind = kind
        self.isSubmodule = isSubmodule
    }
}
