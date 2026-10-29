import Foundation

/// Why a file's details could not be shown.
enum FileInfoError: Error, LocalizedError, Equatable {
    /// The attributes of `path` could not be read (missing, permission denied, ...).
    case unreadable(path: String)

    var errorDescription: String? {
        switch self {
        case let .unreadable(path):
            String(
                format: String(localized: "fileInfo.error.unreadable", table: "Workspace"),
                (path as NSString).abbreviatingWithTildeInPath
            )
        }
    }
}
