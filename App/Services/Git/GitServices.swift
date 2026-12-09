import CoreKit

/// The git services of one workspace, built by the composition root once the shell environment is ready.
struct GitServices: Sendable {
    let status: any GitService
    let ignore: any IgnoreChecking
    /// Find in Files inside a repository (`git grep`).
    let contentSearch: any ContentSearching
    /// The Quick Open index's source inside a repository with the .gitignore toggle on (`git ls-files`).
    let fileEnumerator: any ProjectFileEnumerating
    /// The branch popup: list, switch, stash and switch, create.
    let branches: any GitBranchManaging
    /// The diff tab (round 4).
    let diff: any GitDiffProviding
    /// Staging and discarding in the Changes panel (round 2).
    let index: any GitIndexManaging
    /// The commit area (round 3).
    let commit: any GitCommitting
    /// AI session baselines and "This session" (G2); `nil` (most test fixtures): no baseline is taken.
    var snapshot: (any GitSnapshotting)?
    /// New AI Session in New Worktree… and Remove Worktree… (G5); `nil` (most test fixtures): no worktree service.
    var worktrees: (any GitWorktreeManaging)?
    /// One hunk's stage, unstage and discard from the diff tab (HUNKS); `nil` (most test fixtures): they do nothing.
    var hunks: (any GitHunkApplying)?
    /// The trust step before the user's commit, stage, unstage, discard, switch, stash, branch create and worktree add /
    /// remove (GITTRUST); `nil` (most test fixtures): they run without asking.
    var trust: RepositoryTrustGate?
}
