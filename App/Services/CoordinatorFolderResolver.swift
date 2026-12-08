import Foundation

/// A folder as an opened project names it (`FileManagerFolderValidator`): standardized, its symlinks resolved. Reads
/// the disk, so off the caller's actor. Two resolved folders are compared with `CoordinatorHub.isSameFolder`.
enum CoordinatorFolderResolver {
    @concurrent
    static func resolved(_ folder: URL) async -> URL {
        folder.standardizedFileURL.resolvingSymlinksInPath()
    }
}
