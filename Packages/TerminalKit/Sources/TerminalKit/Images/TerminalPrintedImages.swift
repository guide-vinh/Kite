import Foundation
import TerminalCore

/// The images a terminal tab printed (G11, FR-TERM-101/102): every image path `TerminalImagePathDetector` finds in its
/// scrollback text that names an existing image file, in the order they were printed. The App steps through them in
/// its viewer and opens the last one for Open Last Image in Terminal Output. Pure detection, then file system checks
/// off the main actor; nothing is logged.
public enum TerminalPrintedImages {
    /// Where relative and `~/` paths start, as for a ⌘-click.
    public struct Folders: Sendable, Equatable {
        public var shellFolder: URL?
        public var projectRoot: URL?
        public var home: URL

        public init(shellFolder: URL?, projectRoot: URL?, home: URL) {
            self.shellFolder = shellFolder
            self.projectRoot = projectRoot
            self.home = home
        }
    }

    /// The file extensions read as images (lower-cased): the App's image viewer must decode each one.
    public static var imageExtensions: Set<String> {
        TerminalImagePathDetector.imageExtensions
    }

    /// The existing image files `text` names (symlinks resolved), each once at its last printing, oldest first, at
    /// most `TerminalKitLimits.maxPrintedImages` (the newest kept). Runs off the caller's actor.
    @concurrent
    public static func files(in text: String, folders: Folders) async -> [URL] {
        resolve(TerminalImagePathDetector.paths(inText: text), in: folders)
    }

    /// `files(in:folders:)` for detected paths; blocking file system calls.
    static func resolve(_ paths: [TerminalImagePath], in folders: Folders) -> [URL] {
        let resolverFolders = TerminalImagePathResolver.Folders(
            shellFolder: folders.shellFolder, projectRoot: folders.projectRoot?.path(percentEncoded: false),
            home: folders.home
        )
        var files: [URL] = []
        for path in paths.suffix(TerminalKitLimits.maxPrintedImagePaths) {
            guard let found = TerminalImagePathResolver.resolve(path, in: resolverFolders, skipsAutomounts: true),
                  found.fileExists
            else {
                continue
            }
            files.removeAll { $0 == found.fileURL }
            files.append(found.fileURL)
        }
        return Array(files.suffix(TerminalKitLimits.maxPrintedImages))
    }
}
