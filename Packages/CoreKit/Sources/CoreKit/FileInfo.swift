import Foundation

/// Attributes of one file or folder, as read from disk.
public struct FileInfo: Sendable, Equatable {
    public let url: URL
    public let isDirectory: Bool
    /// Size in bytes (0 for folders).
    public let size: Int64
    /// `nil` when the file system does not report one.
    public let modificationDate: Date?
    /// A bundle/package such as `.app` (it has an icon of its own).
    public let isPackage: Bool
    public let isSymlink: Bool

    public init(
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
