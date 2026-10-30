import Foundation

/// An in-memory index of a project's files and folders for Quick Open.
public protocol FileIndexing: Sendable {
    /// Replaces the index with every entry under `root`. The previous contents are kept if this throws.
    func rebuild(root: URL, options: FileIndexOptions) async throws(SearchError)
    /// Updates the index for a batch of file system changes: re-enumerates each changed directory's subtree, or
    /// rebuilds everything when `event.requiresRescan`. Does nothing before the first successful `rebuild`.
    func apply(_ event: FileChangeEvent) async throws(SearchError)
    /// The best `limit` entries for `query`, best first. An empty (or whitespace-only) query returns no results.
    func search(_ query: String, limit: Int) async -> [FuzzyMatch]
    /// The number of indexed entries.
    var count: Int { get async }
}
