import Foundation

/// How a row or the Get Info block shows an item's icon: a real system icon (looked up by `FileIconKey`) or an SF
/// Symbol.
///
/// [design choice] Folders in the tree use the accent-tinted `folder` symbol, not the real folder icon: at 16 pt the
/// real icon is a pale blue (below 3:1 on the light sidebar) that does not follow the accent or the selection, while
/// the symbol carries the Kite accent, turns white on a selected row and keeps folders and files distinct at a
/// glance. Symlinks keep their symbol so a link never looks like its target. (Comparison render: `r3-folder-icons`.)
enum FileIconSource: Equatable, Sendable {
    /// The accent-tinted `folder` symbol.
    case folderSymbol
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
            return .folderSymbol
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
