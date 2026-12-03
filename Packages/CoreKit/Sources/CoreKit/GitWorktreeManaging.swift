import Foundation

/// Lists, adds and removes the worktrees of a repository. `repository` is any folder inside the project, which may
/// itself be a linked worktree; `worktree` is a worktree's top folder (a linked or the main one).
/// Nothing here fetches or touches the network. Branches are never deleted.
public protocol GitWorktreeManaging: Sendable {
    /// The same service, but its add and remove run no repository hook (the trust step's "Run Without Repository
    /// Hooks").
    func withoutRepositoryHooks() -> any GitWorktreeManaging

    /// - Throws: `.notARepository` or a general git error.
    func context(for repository: URL) async throws(GitError) -> GitWorktreeContext

    /// The name problems of `name` against `context` (the format rules of `git check-ref-format --branch`, `@`,
    /// and collisions with branches and folders), for live validation while the user types. Empty: usable.
    func branchNameIssues(_ name: String, in context: GitWorktreeContext) -> [GitBranchNameIssue]

    /// Creates branch `branch` at the current HEAD of `repository` with its own worktree in
    /// `context.containerFolder/<slug>`, and records the branch it started from as its base. Runs the repository's
    /// checkout hooks and filters, as `git switch` does.
    /// - Throws: `.worktreeInSubmodule`, `.invalidBranchName`, `.branchAlreadyExists`, `.worktreePathExists`,
    ///   `.noCommits`, `.worktreeAddFailed`, `.worktreeBaseNotRecorded` (the worktree exists) or a general error.
    func addWorktree(branch: String, in repository: URL) async throws(GitError) -> GitWorktree

    /// The branch `worktree` was started from (recorded when Kite added it), else the main worktree's branch;
    /// `nil` when nothing fits (the main worktree itself, a detached main worktree, a bare repository).
    func baseBranch(of worktree: URL) async throws(GitError) -> String?

    /// What "Against <base>" compares `worktree` with: `baseBranch(of:)`, the merge base of that branch and the
    /// worktree's HEAD, and its tree. Reads only. `nil` when there is no base branch (as `baseBranch(of:)`), HEAD has
    /// no commits, or the two share no history.
    /// - Throws: `.worktreeNotFound` or a general git error.
    func baseTree(of worktree: URL) async throws(GitError) -> GitWorktreeBase?

    /// What removing `worktree` would lose. Reads only.
    /// - Throws: `.worktreeNotFound` or a general git error.
    func removalCheck(of worktree: URL) async throws(GitError) -> GitWorktreeRemovalCheck

    /// DESTRUCTIVE — call ONLY from an explicit user action after a confirmation. Re-checks first, then runs
    /// `git worktree remove`. `consent` is what the confirmed dialog named: `.clean` (the one confirmation),
    /// `.keepingUnmergedCommits` or `.discardingChanges` (both only after the second confirmation, which names what is
    /// lost). It must equal the fresh check's `requiredConsent`, else nothing runs (`.worktreeNotRemovable`).
    /// `--force` is passed only for `.discardingChanges`. Never removes the main or a locked worktree, never deletes
    /// the branch (unmerged commits stay on it), never prunes.
    /// - Throws: `.cannotRemoveMainWorktree`, `.worktreeLocked`, `.worktreeNotRemovable`, `.worktreeRemoveFailed`,
    ///   `.worktreeNotFound` or a general git error.
    func removeWorktree(at worktree: URL, consent: GitWorktreeRemovalConsent) async throws(GitError)
}
