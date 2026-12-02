import Foundation
import TerminalCore

/// Turns a printed image path (`TerminalImagePath`, G11) into a file. Touches the file system, so `resolution(of:in:)`
/// runs off the main actor.
///
/// - Each candidate is tried in order (quoted or joined over spaces first, the run as printed last). `~/…` is under
///   the user's home folder; an absolute path is used as printed; a relative one is tried against the shell's folder,
///   then the project root (`TerminalPathLocationResolver.candidates`).
/// - The first that is an existing regular file with an image extension after resolving symlinks wins, inside the
///   project or not: an image is only ever shown, never launched.
/// - None: the first printed candidate (not a joined guess) where it would be, marked missing, so the viewer can say
///   so; `nil` when only a joined guess covered the click.
enum TerminalImagePathResolver {
    /// Where a resolved path was found.
    struct Resolution: Sendable, Equatable {
        let fileURL: URL
        let fileExists: Bool
        /// The candidate that named it (its cells are underlined on ⌘-hover).
        let candidate: TerminalImagePath.Candidate
    }

    /// Where relative and `~/` paths start.
    struct Folders: Sendable, Equatable {
        var shellFolder: URL?
        var projectRoot: String?
        var home: URL
    }

    private static let homePrefix = "~/"

    /// `resolve(_:in:)` on the global concurrent executor, never on the caller's actor.
    @concurrent
    static func resolution(
        of image: TerminalImagePath,
        in folders: Folders,
        skipsAutomounts: Bool = false
    ) async -> Resolution? {
        resolve(image, in: folders, skipsAutomounts: skipsAutomounts)
    }

    /// The resolution of `image`; blocking file system calls. `skipsAutomounts` (a hover or the printed-images scan,
    /// not a click): a candidate in or linked into an automounted folder is not looked up (`TerminalAutomountGuard`).
    static func resolve(_ image: TerminalImagePath, in folders: Folders, skipsAutomounts: Bool = false) -> Resolution? {
        let automountRoots = skipsAutomounts ? TerminalAutomountGuard.roots() : nil
        for candidate in image.candidates {
            for path in absolutePaths(for: candidate.path, in: folders) {
                if let file = existingImage(at: path, avoiding: automountRoots) {
                    return Resolution(fileURL: file, fileExists: true, candidate: candidate)
                }
            }
        }
        guard let printed = image.candidates.first(where: \.kind.isPrinted),
              let path = absolutePaths(for: printed.path, in: folders).first
        else {
            return nil
        }
        return Resolution(fileURL: URL(filePath: path), fileExists: false, candidate: printed)
    }

    /// The absolute, standardized paths to try for `path`, in order.
    static func absolutePaths(for path: String, in folders: Folders) -> [String] {
        if path.hasPrefix(homePrefix) {
            let rest = String(path.dropFirst(homePrefix.count))
            return [folders.home.appending(path: rest).standardizedFileURL.path(percentEncoded: false)]
        }
        return TerminalPathLocationResolver.candidates(
            for: path, shellFolder: folders.shellFolder, projectRoot: folders.projectRoot
        )
    }

    /// The file at `path` with symlinks resolved, when it is an existing regular file and the path or the file has an
    /// image extension; `nil` without a lookup when it is in or linked into one of `automountRoots`.
    static func existingImage(at path: String, avoiding automountRoots: [String]? = nil) -> URL? {
        let printed = URL(filePath: path)
        let resolved: URL
        if let automountRoots {
            guard let local = TerminalAutomountGuard.localPath(path, roots: automountRoots) else { return nil }
            // Already free of symlinks; this only gives the same spelling as below (`/private/var` → `/var`).
            resolved = URL(filePath: local).resolvingSymlinksInPath()
        } else {
            resolved = printed.resolvingSymlinksInPath()
        }
        let extensions = TerminalImagePathDetector.imageExtensions
        guard extensions.contains(printed.pathExtension.lowercased())
            || extensions.contains(resolved.pathExtension.lowercased())
        else {
            return nil
        }
        // `try?`: an item whose attributes cannot be read is treated as missing.
        let values = try? resolved.resourceValues(forKeys: [.isRegularFileKey])
        return values?.isRegularFile == true ? resolved : nil
    }
}
