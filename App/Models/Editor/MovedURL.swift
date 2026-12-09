import Foundation

/// Where a URL ends up when an item it names, or an item it lies inside, is renamed. Pure; compares standardized
/// paths component-wise (`DirectoryKey`), so `/a/bc` is not inside `/a/b`.
enum MovedURL {
    /// `url` rebased from `old` onto `new`: `new` itself when `url` names `old`, `new` + the rest of the path when
    /// `url` lies inside `old`, otherwise `nil` (the rename does not affect it).
    static func rebased(_ url: URL, from old: URL, to new: URL) -> URL? {
        let key = DirectoryKey(url)
        let oldKey = DirectoryKey(old)
        if key == oldKey {
            return new
        }
        guard let relativePath = key.relativePath(from: oldKey) else {
            return nil
        }
        return new.appending(path: relativePath, directoryHint: url.hasDirectoryPath ? .isDirectory : .notDirectory)
    }
}
