import Foundation
import Observation

/// The single error slot of a workspace: the tree, the git panel, the file details and the watcher report here,
/// and the latest message wins. Shown in the window's error banner until dismissed.
@MainActor
@Observable
final class WorkspaceErrorReporter {
    private(set) var message: String?

    func report(_ error: any Error) {
        message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }

    func dismiss() {
        message = nil
    }
}
