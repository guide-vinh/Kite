import Foundation

/// Searches the text of a project's files (Find in Files).
public protocol ContentSearching: Sendable {
    /// At most `limit` matching lines under `root`; `isTruncated` tells whether more exist.
    /// - Throws: `.invalidPattern` for a malformed regular expression, `.cancelled` when the calling task is
    ///   cancelled, `.git`/`.fileSystem` for other failures.
    func search(_ query: ContentSearchQuery, in root: URL, limit: Int) async throws(SearchError) -> ContentSearchResult
}
