import Foundation

/// A cheap identity of a file's on-disk state, used to tell "changed on disk" from "unchanged".
public struct FileFingerprint: Sendable, Equatable, Hashable {
    /// `nil` when the file system does not report one.
    public let modificationDate: Date?
    /// Size in bytes.
    public let size: Int64
    /// The file's inode number; it changes when the file is replaced (for example by an atomic save).
    public let fileIdentifier: UInt64?

    public init(modificationDate: Date?, size: Int64, fileIdentifier: UInt64?) {
        self.modificationDate = modificationDate
        self.size = size
        self.fileIdentifier = fileIdentifier
    }
}
