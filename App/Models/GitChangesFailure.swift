import Foundation

/// A sentence for the workspace's error banner from the Changes panel: `WorkspaceErrorReporter` shows the description.
struct GitChangesFailure: Error, LocalizedError, Equatable {
    let message: String

    var errorDescription: String? {
        message
    }
}
