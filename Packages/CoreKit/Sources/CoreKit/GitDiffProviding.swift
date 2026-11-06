import Foundation

/// Computes the diff of one file. `repository` is the repository root or any folder inside it.
public protocol GitDiffProviding: Sendable {
    /// - Throws: `.unsupportedPath` for a path that is not valid UTF-8, `.parseFailed`, or a general git error.
    func diff(_ request: GitDiffRequest, in repository: URL) async throws(GitError) -> GitDiffResult
}
