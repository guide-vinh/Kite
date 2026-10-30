import CoreKit
import Foundation

/// Keeps file operations inside the project folder.
///
/// Folders are compared by their real paths (`realpath(3)`: symlinks, `.` and `..` resolved) component by
/// component, so `/a/bc` is not inside `/a/b` and a symlinked folder inside the project that points outside it
/// counts as outside. An item's own last component is never resolved: renaming or trashing a symlink acts on the
/// link itself, never on its target.
enum ProjectContainment {
    /// Throws `.outsideProject` unless `folder` is `root` or inside it.
    static func checkFolder(_ folder: URL, root: URL) throws(FileSystemError) {
        let rootComponents = try realComponents(of: root)
        let folderComponents = try realComponents(of: folder)
        guard folderComponents.starts(with: rootComponents) else {
            throw .outsideProject(folder)
        }
    }

    /// Throws `.projectRootNotModifiable` for `root` itself and `.outsideProject` unless `item`'s parent folder is
    /// `root` or inside it.
    static func checkItem(_ item: URL, root: URL) throws(FileSystemError) {
        let standardized = item.standardizedFileURL
        let rootComponents = try realComponents(of: root)
        let parentComponents = try realComponents(of: standardized.deletingLastPathComponent())
        if parentComponents + [standardized.lastPathComponent] == rootComponents {
            throw .projectRootNotModifiable(item)
        }
        guard parentComponents.starts(with: rootComponents) else {
            throw .outsideProject(item)
        }
    }

    /// The path components of `url` with every symlink resolved; the folder must exist.
    static func realComponents(of url: URL) throws(FileSystemError) -> [String] {
        let path = url.standardizedFileURL.path(percentEncoded: false)
        guard let resolved = realpath(path, nil) else {
            throw FileSystemErrorMapping.mapOperation(errno: errno, url: url)
        }
        defer { free(resolved) }
        return URL(filePath: String(cString: resolved), directoryHint: .isDirectory).pathComponents
    }
}
