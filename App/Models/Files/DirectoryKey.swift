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

    var url: URL {
        URL(filePath: path, directoryHint: .isDirectory)
    }

    /// The directory this one is in; the top of the disk is its own parent.
    var parent: DirectoryKey {
        DirectoryKey(url.deletingLastPathComponent())
    }

    /// Whether this directory lies strictly inside `ancestor`.
    func isDescendant(of ancestor: DirectoryKey) -> Bool {
        path != ancestor.path && path.hasPrefix(ancestor.childPrefix)
    }

    /// This path relative to `ancestor` (no leading separator); `nil` unless it lies strictly inside `ancestor`.
    func relativePath(from ancestor: DirectoryKey) -> String? {
        guard isDescendant(of: ancestor) else {
            return nil
        }
        return String(path.dropFirst(ancestor.childPrefix.count))
    }

    /// What every path strictly inside this one starts with.
    private var childPrefix: String {
        path == Self.separator ? path : path + Self.separator
    }
}
