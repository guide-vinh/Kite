import Foundation

/// Lists the contents of a directory for the file tree. Implementations do I/O off the caller's actor.
public protocol DirectoryListing: Sendable {
    /// Lists exactly one level of `directory`. Never recurses, never follows symlinks.
    func children(of directory: URL, options: ListingOptions) async throws(FileSystemError) -> [FileNode]
}
