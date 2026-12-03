import Foundation

/// Lists, switches and creates local branches. `repository` is the repository root or any folder inside it.
public protocol GitBranchManaging: Sendable {
    /// The same service, but its switch, stash and create run no repository hook (the trust step's "Run Without
    /// Repository Hooks").
    func withoutRepositoryHooks() -> any GitBranchManaging

    /// Local branches (`refs/heads/`), most recent committer date first. An unborn current branch is not listed
    /// (HEAD state comes from `GitService.status(at:)`).
    func branches(in repository: URL) async throws(GitError) -> [GitBranch]
    /// `git switch`; uncommitted changes are carried like git does.
    /// - Throws: `.inProgressOperation`, `.branchNotFound`, `.wouldOverwrite` or a general git error.
    func switchBranch(to name: String, in repository: URL) async throws(GitError)
    /// DESTRUCTIVE-ADJACENT — call ONLY from an explicit user action after a confirmation. Stashes all changes
    /// including untracked files, then switches. The stash is never popped automatically.
    /// - Throws: like `switchBranch`, and `.switchFailedAfterStash` when the switch failed after stashing.
    func stashAndSwitch(to name: String, in repository: URL) async throws(GitError) -> GitStashSwitchOutcome
    /// - Throws: `.invalidBranchName`, `.branchAlreadyExists`, `.inProgressOperation` (when switching) or
    ///   `.noCommits` (not switching, on an unborn branch).
    func createBranch(named name: String, switchToIt: Bool, in repository: URL) async throws(GitError)
}
