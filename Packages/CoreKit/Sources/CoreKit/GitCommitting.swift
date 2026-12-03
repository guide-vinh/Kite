import Foundation

/// Creates commits. `repository` is the repository root or any folder inside it.
public protocol GitCommitting: Sendable {
    /// The same service, but its commit runs no repository hook (`core.hooksPath` pointing at nothing): the trust
    /// step's "Run Without Repository Hooks".
    func withoutRepositoryHooks() -> any GitCommitting

    /// `git commit -F -` (message on stdin); runs the user's hooks and honours their config. Never `--no-verify`.
    /// - Throws: `.emptyCommitMessage`, `.noCommits` (amend on an unborn branch), `.nothingToCommit`,
    ///   `.commitFailed(output:)` (e.g. a hook rejected the commit) or a general git error.
    func commit(message: String, amend: Bool, in repository: URL) async throws(GitError) -> GitCommitResult

    /// The commit HEAD points at, the one an amend would replace; `nil` on an unborn branch. Reads only.
    func lastCommit(in repository: URL) async throws(GitError) -> GitCommitSummary?

    /// Whether git has both a committer and an author identity. Only git's exit code is read, never its output.
    func isIdentityConfigured(in repository: URL) async throws(GitError) -> Bool

    /// The message git prepared for the merge in progress, without comment lines (the repository's
    /// `core.commentChar`) and trailing blank lines; `nil` when there is none. Reads only.
    func pendingMergeMessage(in repository: URL) async throws(GitError) -> String?
}
