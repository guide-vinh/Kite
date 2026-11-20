import Foundation

/// Why a single file could not be opened (File > Open File…, a file dropped on the Dock icon, `open -a Kite <file>`;
/// FR-PRJ-11). Shown in the current project window's banner, else the Welcome banner (`ProjectOpenError.file`).
enum FileOpenError: Error, LocalizedError, Equatable {
    /// Nothing exists at `path`.
    case notFound(path: String)
    /// `path` is a folder, or the URL is not a file on this Mac (`path` is then the whole URL).
    case notAFile(path: String)
    /// The file exists but cannot be read (no permission).
    case unreadable(path: String)
    /// No project window is open and the file's folder is too broad to open as its project (the home folder, a volume
    /// root or `/`; `ProjectFolderBreadth`).
    case needsProject(path: String)

    var errorDescription: String? {
        switch self {
        case let .notFound(path):
            String(
                localized: "error.file.notFound",
                defaultValue: "The file “\(Self.displayPath(path))” could not be found."
            )
        case let .notAFile(path):
            String(localized: "error.file.notAFile", defaultValue: "“\(Self.displayPath(path))” is not a file.")
        case let .unreadable(path):
            String(
                localized: "error.file.unreadable",
                defaultValue: "The file “\(Self.displayPath(path))” could not be read."
            )
        case let .needsProject(path):
            String(
                localized: "error.file.needsProject",
                defaultValue: """
                Kite opens a file in a project window. Open a project first, or move “\(Self.displayPath(path))” into \
                a folder.
                """
            )
        }
    }

    private static func displayPath(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }
}
