import Foundation
@testable import Kite

/// `FolderValidating` that maps each known URL to a different canonical URL (as resolving a symlink would) and
/// counts validations; every other path is missing.
final class CanonicalizingFolderValidator: FolderValidating, @unchecked Sendable {
    let canonical: [URL: URL]
    private let lock = NSLock()
    private var count = 0

    init(canonical: [URL: URL]) {
        self.canonical = canonical
    }

    /// How many times `validateDirectory` was called.
    var validationCount: Int {
        lock.withLock { count }
    }

    func validateDirectory(_ url: URL) async throws(ProjectOpenError) -> URL {
        lock.withLock { count += 1 }
        guard let resolved = canonical[url] else {
            throw .notFound(path: url.path(percentEncoded: false))
        }
        return resolved
    }

    func isExistingDirectory(_ url: URL) async -> Bool {
        canonical[url] != nil
    }
}
