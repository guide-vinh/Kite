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
    /// A link to a folder that holds the link itself (its target is the link's own folder or one above it): shown as
    /// a leaf, so the tree never opens the same folder inside itself (FIXBASICS).
    public let isLinkToItsOwnFolder: Bool

    public var id: URL {
        url
    }

    /// Whether the tree may expand this node: a folder, or a link to one (FIXBASICS: a link to a folder opens as a
    /// folder), never a package or a link to the folder it is in or one above it (no loop).
    public var isExpandable: Bool {
        isDirectory && !isPackage && !isLinkToItsOwnFolder
    }

    public init(
        url: URL, name: String, isDirectory: Bool, isHidden: Bool, isSymlink: Bool, isPackage: Bool,
        isLinkToItsOwnFolder: Bool = false
    ) {
        self.url = url
        self.name = name
        self.isDirectory = isDirectory
        self.isHidden = isHidden
        self.isSymlink = isSymlink
        self.isPackage = isPackage
        self.isLinkToItsOwnFolder = isLinkToItsOwnFolder
    }
}
