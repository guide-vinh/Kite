import Foundation

/// Identity of a directory for matching tree folders with file system events.
///
/// Built from the standardized path without a trailing slash, so `…/src/` (event URLs) and `…/src`
/// name the same folder. Pure; never touches the disk.
struct DirectoryKey: Hashable, Sendable {
    private static let separator = "/"

    let path: String

    init(_ url: URL) {
        var path = url.standardizedFileURL.path(percentEncoded: false)
        while path.count > 1, path.hasSuffix(Self.separator) {
            path.removeLast()
        }
        self.path = path
    }

    /// Whether this directory lies strictly inside `ancestor`.
    func isDescendant(of ancestor: DirectoryKey) -> Bool {
        let prefix = ancestor.path == Self.separator ? ancestor.path : ancestor.path + Self.separator
        return path != ancestor.path && path.hasPrefix(prefix)
    }
}
