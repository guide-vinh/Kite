import Foundation

/// Decides which paths a repository's ignore rules (`.gitignore`, `info/exclude`, `core.excludesFile`) exclude.
public protocol IgnoreChecking: Sendable {
    /// The subset of `paths` (the caller's original `URL` values) that git ignores.
    /// Paths outside `repositoryRoot`, and the root itself, are never part of the result.
    /// Tracked files are never reported, even when they match an ignore pattern.
    func ignoredPaths(_ paths: [URL], repositoryRoot: URL) async throws(GitError) -> Set<URL>
}
