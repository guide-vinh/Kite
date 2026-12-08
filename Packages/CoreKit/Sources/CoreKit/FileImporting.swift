import Foundation

/// Copies files and folders from anywhere on the Mac into a project folder.
///
/// The source is never changed. Nothing in the project is overwritten or deleted: an item in the way is refused, kept,
/// or moved to the Trash (`FileImportPolicy`).
public protocol FileImporting: Sendable {
    /// Copies `source` (a folder with everything in it) into `folder` (`root` or inside it); returns the copy's URL.
    /// The copy appears under its name only once it is complete.
    func copy(_ source: URL, into folder: URL, root: URL, policy: FileImportPolicy) async throws(FileSystemError) -> URL
}
