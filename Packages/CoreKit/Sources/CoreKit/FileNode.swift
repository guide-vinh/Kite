import Foundation

/// One entry of a directory listing.
public struct FileNode: Sendable, Equatable, Hashable, Identifiable {
    public let url: URL
    public let name: String
    /// For a symlink: whether its target is a directory (`false` if the link is broken).
    public let isDirectory: Bool
    /// A dotfile or an entry with the hidden file flag.
    public let isHidden: Bool
    public let isSymlink: Bool
    /// A bundle/package such as `.app`; shown as a leaf.
    public let isPackage: Bool

    public var id: URL {
        url
    }

    /// Whether the tree may expand this node. Packages and symlinks are never expanded (no symlink loops).
    public var isExpandable: Bool {
        isDirectory && !isPackage && !isSymlink
    }

    public init(url: URL, name: String, isDirectory: Bool, isHidden: Bool, isSymlink: Bool, isPackage: Bool) {
        self.url = url
        self.name = name
        self.isDirectory = isDirectory
        self.isHidden = isHidden
        self.isSymlink = isSymlink
        self.isPackage = isPackage
    }
}
