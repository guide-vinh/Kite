import Foundation

/// A file tree action that failed outside the file operation service (shown in the window's error banner).
enum FileActionError: Error, LocalizedError, Equatable {
    /// The system found no app to open the item, or the app could not open it.
    case openFailed(path: String)

    var errorDescription: String? {
        switch self {
        case let .openFailed(path):
            String(localized: "fileAction.error.openFailed \(path)", table: "Workspace")
        }
    }
}
