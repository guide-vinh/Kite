import Foundation

/// Computes the diff of one file. `repository` is the repository root or any folder inside it.
public protocol GitDiffProviding: Sendable {
    /// - Throws: `.unsupportedPath` for a path that is not valid UTF-8, `.parseFailed`, or a general git error.
    func diff(_ request: GitDiffRequest, in repository: URL) async throws(GitError) -> GitDiffResult

    /// The sizes of the sides `request` compares: blobs for HEAD, the index and snapshot trees, the worktree file for
    /// the unstaged and untracked new side. A side that does not exist is `nil`.
    /// - Throws: `.unsupportedPath` for a path that is not valid UTF-8, or a general git error.
    func sizes(_ request: GitDiffRequest, in repository: URL) async throws(GitError) -> GitDiffSizes
}
