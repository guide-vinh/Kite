import Foundation

/// What the App needs to offer a new worktree for a project: where its folder would go, the branch it would start
/// from and the names already taken.
public struct GitWorktreeContext: Sendable, Equatable {
    /// The main worktree's folder (the bare repository folder for a bare repository).
    public var mainWorktree: URL
    /// `<parent of mainWorktree>/<mainWorktree folder name>-worktrees`; a new worktree goes to `<container>/<slug>`.
    /// It may not exist yet.
    public var containerFolder: URL
    /// The short branch name of the folder the context was read for; `nil` when its HEAD is detached.
    public var currentBranch: String?
    /// The repository is a submodule: adding a worktree is refused.
    public var isSubmodule: Bool
    public var isBare: Bool
    /// Local branch names, sorted.
    public var existingBranches: [String]
    /// Names of the entries already in `containerFolder` (empty when it does not exist), sorted.
    public var existingFolderNames: [String]
    /// The first free `ai-session-<n>` name.
    public var suggestedBranch: String
    /// Every worktree, the main one first.
    public var worktrees: [GitWorktree]

    public init(
        mainWorktree: URL,
        containerFolder: URL,
        currentBranch: String?,
        isSubmodule: Bool,
        isBare: Bool,
        existingBranches: [String],
        existingFolderNames: [String],
        suggestedBranch: String,
        worktrees: [GitWorktree]
    ) {
        self.mainWorktree = mainWorktree
        self.containerFolder = containerFolder
        self.currentBranch = currentBranch
        self.isSubmodule = isSubmodule
        self.isBare = isBare
        self.existingBranches = existingBranches
        self.existingFolderNames = existingFolderNames
        self.suggestedBranch = suggestedBranch
        self.worktrees = worktrees
    }
}
