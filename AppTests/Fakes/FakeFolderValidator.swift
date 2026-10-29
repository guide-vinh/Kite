import Foundation
@testable import Kite

/// `FolderValidating` over a fixed set of directories and files; every other path is missing.
struct FakeFolderValidator: FolderValidating {
    var directories: Set<URL> = []
    var files: Set<URL> = []

    func validateDirectory(_ url: URL) async throws(ProjectOpenError) -> URL {
        if directories.contains(url) {
            return url
        }
        if files.contains(url) {
            throw .notADirectory(path: url.path(percentEncoded: false))
        }
        throw .notFound(path: url.path(percentEncoded: false))
    }

    func isExistingDirectory(_ url: URL) async -> Bool {
        directories.contains(url)
    }
}
