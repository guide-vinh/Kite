import Foundation

/// How the Get Info block (and the search popups and Welcome rows) show an item's icon: a real system icon (looked up
/// by `FileIconKey`) or an SF Symbol. The tree, Changes and editor tabs use SF Symbols instead (`FileTypeSymbol`,
/// Floating Glass spec §7). Symlinks keep their symbol so a link never looks like its target.
enum FileIconSource: Equatable, Sendable {
    /// The `arrow.up.right.square` symbol of a symbolic link.
    case symlinkSymbol
    /// A real system icon.
    case icon(FileIconKey)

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
