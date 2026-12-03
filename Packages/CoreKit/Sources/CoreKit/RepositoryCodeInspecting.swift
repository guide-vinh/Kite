import Foundation

/// Finds the code a repository chose itself that git runs during the commands the user starts (commit, stage, switch,
/// worktree add, …): executable hooks and config keys in the repository's own config that name commands. Runs none of
/// it: it reads config and lists files only.
public protocol RepositoryCodeInspecting: Sendable {
    /// `repository` is the repository root or any folder inside it.
    /// - Throws: `.notARepository` or a general git error.
    func repositoryCode(in repository: URL) async throws(GitError) -> RepositoryCodeReport
}
