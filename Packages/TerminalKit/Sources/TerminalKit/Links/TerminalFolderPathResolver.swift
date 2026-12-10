import Foundation
import TerminalCore

/// Turns a printed folder path (FOLDERLINK, FR-TERM-107) into an existing folder. Touches the file system, so the
/// async calls run off the main actor. Only absolute and `~/` readings are tried, in order. Symlinks are resolved
/// first, and a path in or linked into an automounted folder is never looked up, on a click either
/// (`TerminalAutomountGuard`), so nothing is mounted.
enum TerminalFolderPathResolver {
    /// The reading that names an existing folder, for the hover (`TerminalImagePathVerifier`).
    @concurrent
    static func resolution(
        of folder: TerminalImagePath,
        in folders: TerminalImagePathResolver.Folders
    ) async -> TerminalImagePathResolver.Resolution? {
        resolve(folder, home: folders.home)
    }

    /// What a click does: opens the folder in Finder, or only selects a package (an app, a project file); `nil` when
    /// no reading names an existing folder.
    @concurrent
    static func action(for folder: TerminalImagePath, home: URL) async -> TerminalLinkAction? {
        guard let found = resolve(folder, home: home) else {
            return nil
        }
        return isPackage(found.fileURL) ? .revealInFinder(found.fileURL) : .openFolder(found.fileURL)
    }

    /// Blocking file system calls.
    static func resolve(
        _ folder: TerminalImagePath,
        home: URL,
        automountRoots: [String] = TerminalAutomountGuard.roots()
    ) -> TerminalImagePathResolver.Resolution? {
        let folders = TerminalImagePathResolver.Folders(shellFolder: nil, projectRoot: nil, home: home)
        for candidate in folder.candidates {
            for path in TerminalImagePathResolver.absolutePaths(for: candidate.path, in: folders) {
                if let url = existingFolder(at: path, avoiding: automountRoots) {
                    return .init(fileURL: url, fileExists: true, candidate: candidate)
                }
            }
        }
        return nil
    }

    private static func existingFolder(at path: String, avoiding automountRoots: [String]) -> URL? {
        guard let local = TerminalAutomountGuard.localPath(path, roots: automountRoots) else {
            return nil
        }
        // Already free of symlinks; this only gives the usual spelling (`/private/var` → `/var`).
        let url = URL(filePath: local).resolvingSymlinksInPath()
        // `try?`: an item whose attributes cannot be read is treated as missing.
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
        return values?.isDirectory == true ? url : nil
    }

    /// True for a package; also when that cannot be read, so the folder is then only selected.
    private static func isPackage(_ url: URL) -> Bool {
        // `try?`: see above, unreadable counts as a package.
        let values = try? url.resourceValues(forKeys: [.isPackageKey, .isApplicationKey])
        return values?.isPackage != false || values?.isApplication == true
    }
}
