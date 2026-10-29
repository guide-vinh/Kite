import Foundation

/// Reads the state of the git repository that contains a folder.
public protocol GitService: Sendable {
    /// The status of the repository containing `folder` (which may be a subdirectory of the repository).
    /// - Throws: `.notARepository` when `folder` is not inside a repository, `.gitNotFound`,
    ///   `.processFailed`, `.commandFailed` or `.parseFailed`.
    func status(at folder: URL) async throws(GitError) -> GitRepositoryStatus
}
