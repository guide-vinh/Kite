import Foundation

/// Attributes of one file or folder, as read from disk.
struct FileInfo: Sendable, Equatable {
    let url: URL
    let isDirectory: Bool
    /// Size in bytes (0 for folders).
    let size: Int64
    /// `nil` when the file system does not report one.
    let modificationDate: Date?
    /// A bundle/package such as `.app` (it has an icon of its own).
    let isPackage: Bool
    let isSymlink: Bool

    init(
        url: URL,
        isDirectory: Bool,
        size: Int64,
        modificationDate: Date?,
        isPackage: Bool = false,
        isSymlink: Bool = false
    ) {
        self.url = url
        self.isDirectory = isDirectory
        self.size = size
        self.modificationDate = modificationDate
        self.isPackage = isPackage
        self.isSymlink = isSymlink
    }
}
