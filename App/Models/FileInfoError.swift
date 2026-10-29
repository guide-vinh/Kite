import Foundation

/// Why a file's details could not be shown.
enum FileInfoError: Error, LocalizedError, Equatable {
    /// The attributes of `path` could not be read (missing, permission denied, ...).
    case unreadable(path: String)

    var errorDescription: String? {
        switch self {
        case let .unreadable(path):
            unreadableMessage(path: (path as NSString).abbreviatingWithTildeInPath)
        }
    }

    private func unreadableMessage(path: String) -> String {
        String(
            localized: "fileInfo.error.unreadable",
            defaultValue: "The details of “\(path)” could not be read.",
            table: "Workspace"
        )
    }
}
