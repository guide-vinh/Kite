import Foundation

/// Attributes of one file or folder, as read from disk.
struct FileInfo: Sendable, Equatable {
    let url: URL
    let isDirectory: Bool
    /// Size in bytes (0 for folders).
    let size: Int64
    /// `nil` when the file system does not report one.
    let modificationDate: Date?
}
