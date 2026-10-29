import Foundation

/// How a row or the Get Info block shows an item's icon: a real system icon (looked up by `FileIconKey`) or an SF
/// Symbol.
///
/// [requirement] Kite Sky spec "Real file icons: NSWorkspace … for every row": tree folders use the system's generic
/// folder icon (one cached `FileIconKey.folder`, so a large tree still needs only a few dozen icons). This replaces
/// the round-3 accent `folder` symbol. Symlinks keep their symbol so a link never looks like its target.
enum FileIconSource: Equatable, Sendable {
    /// The `arrow.up.right.square` symbol of a symbolic link.
    case symlinkSymbol
    /// A real system icon.
    case icon(FileIconKey)

    /// The icon of a tree row.
    static func treeItem(url: URL, isDirectory: Bool, isPackage: Bool, isSymlink: Bool) -> FileIconSource {
        if isSymlink {
            return .symlinkSymbol
        }
        if isPackage {
            return .icon(.path(url.path(percentEncoded: false)))
        }
        if isDirectory {
            return .icon(.folder)
        }
        return .icon(fileType(ofName: url.lastPathComponent))
    }

    /// The icon of the Get Info block (64 pt): folders, packages and links show their own real icon (by path, as in
    /// Finder); regular files their type's icon.
    static func detailItem(url: URL, isDirectory: Bool, isPackage: Bool, isSymlink: Bool) -> FileIconSource {
        if isDirectory || isPackage || isSymlink {
            return .icon(.path(url.path(percentEncoded: false)))
        }
        return .icon(fileType(ofName: url.lastPathComponent))
    }

    /// The type key of a regular file named `name` (the last component of a path).
    static func fileType(ofName name: String) -> FileIconKey {
        .type((name as NSString).pathExtension.lowercased())
    }
}
