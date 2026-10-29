import Foundation

/// Why a folder could not be opened as a project.
enum ProjectOpenError: Error, LocalizedError, Equatable {
    /// Nothing exists at `path`.
    case notFound(path: String)
    /// `path` exists but is not a directory.
    case notADirectory(path: String)

    var errorDescription: String? {
        switch self {
        case let .notFound(path):
            String(
                localized: "error.project.notFound",
                defaultValue: "The folder “\(Self.displayPath(path))” could not be found."
            )
        case let .notADirectory(path):
            String(
                localized: "error.project.notADirectory",
                defaultValue: "“\(Self.displayPath(path))” is not a folder."
            )
        }
    }

    private static func displayPath(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }
}
