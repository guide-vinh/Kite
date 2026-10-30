import Foundation

/// Creates, renames and trashes files and folders inside a project folder.
///
/// Every call checks the name with `FileNameValidator` and refuses to touch anything outside `root` (symlinks of
/// the containing folder resolved) or `root` itself. Nothing is ever deleted permanently or overwritten.
public protocol FileOperating: Sendable {
    /// Creates an empty file `name` in `directory` (inside `root`); returns its URL. Never overwrites.
    func createFile(named name: String, in directory: URL, root: URL) async throws(FileSystemError) -> URL
    /// Creates an empty folder `name` in `directory` (inside `root`); returns its URL. Never overwrites.
    func createFolder(named name: String, in directory: URL, root: URL) async throws(FileSystemError) -> URL
    /// Renames `item` in place (same parent); returns the new URL.
    func rename(_ item: URL, to newName: String, root: URL) async throws(FileSystemError) -> URL
    /// Moves `item` to the Trash (recoverable); returns the URL in the Trash when known.
    @discardableResult
    func moveToTrash(_ item: URL, root: URL) async throws(FileSystemError) -> URL?
}
