import Foundation

/// Checks folders on disk before they are opened as projects.
protocol FolderValidating: Sendable {
    /// Returns the canonical (standardized, symlinks resolved) directory URL, or throws.
    func validateDirectory(_ url: URL) async throws(ProjectOpenError) -> URL
    /// Whether `url` currently names an existing directory.
    func isExistingDirectory(_ url: URL) async -> Bool
}
