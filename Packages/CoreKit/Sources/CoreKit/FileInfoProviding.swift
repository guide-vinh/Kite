import Foundation

/// Reads the attributes of one file or folder for the main area's details.
public protocol FileInfoProviding: Sendable {
    /// Reads `url`'s attributes off the caller's actor.
    func info(for url: URL) async throws(FileInfoError) -> FileInfo
}
