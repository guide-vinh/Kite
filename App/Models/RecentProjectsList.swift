import Foundation

/// The recent projects list: most recent first, no duplicates, at most `limit` entries.
///
/// Pure value type; URLs are expected to be canonical (see `FolderValidating`). Two URLs that name the same
/// path (e.g. with and without a trailing slash) count as duplicates.
struct RecentProjectsList: Sendable, Equatable {
    private(set) var urls: [URL]
    let limit: Int

    init(urls: [URL], limit: Int = Limits.maxRecentProjects) {
        self.limit = limit
        var unique: [URL] = []
        for url in urls where !unique.contains(where: { Self.sameLocation($0, url) }) {
            unique.append(url)
        }
        self.urls = Array(unique.prefix(max(limit, 0)))
    }

    /// Returns a list with `url` at the front, any earlier entry for it removed, capped at `limit`.
    func inserting(_ url: URL) -> RecentProjectsList {
        RecentProjectsList(urls: [url] + urls, limit: limit)
    }

    /// Returns a list without `url`.
    func removing(_ url: URL) -> RecentProjectsList {
        RecentProjectsList(urls: urls.filter { !Self.sameLocation($0, url) }, limit: limit)
    }

    private static func sameLocation(_ lhs: URL, _ rhs: URL) -> Bool {
        normalizedPath(lhs) == normalizedPath(rhs)
    }

    private static func normalizedPath(_ url: URL) -> String {
        let path = url.standardizedFileURL.path(percentEncoded: false)
        guard path.count > 1, path.hasSuffix("/") else {
            return path
        }
        return String(path.dropLast())
    }
}
