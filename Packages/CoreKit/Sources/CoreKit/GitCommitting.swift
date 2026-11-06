import Foundation

/// Creates commits. `repository` is the repository root or any folder inside it.
public protocol GitCommitting: Sendable {
    /// `git commit -F -` (message on stdin); runs the user's hooks and honours their config. Never `--no-verify`.
    /// - Throws: `.emptyCommitMessage`, `.noCommits` (amend on an unborn branch), `.nothingToCommit`,
    ///   `.commitFailed(output:)` (e.g. a hook rejected the commit) or a general git error.
    func commit(message: String, amend: Bool, in repository: URL) async throws(GitError) -> GitCommitResult
}
