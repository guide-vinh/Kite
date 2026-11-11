import Foundation
import Observation

/// The single error slot of a workspace: the tree, the git panel, the file details and the watcher report here,
/// and the latest message wins. Shown in the window's error banner until dismissed. A watcher failure keeps its
/// `WatchFailure` too, so the banner can word it in the view's language and offer Retry.
@MainActor
@Observable
final class WorkspaceErrorReporter {
    private(set) var message: String?
    /// The watcher failure the banner shows (with Retry); `nil` when the message is about something else.
    private(set) var watchFailure: WatchFailure?

    func report(_ error: any Error) {
        message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        watchFailure = nil
    }

    /// The watcher could not start: replaces the message (a failed Retry reports again, so the banner stays).
    func report(_ failure: WatchFailure) {
        message = failure.message()
        watchFailure = failure
    }

    /// The watcher runs again: the banner goes if it still shows the watcher failure (a later error stays).
    func watchRecovered() {
        if watchFailure != nil {
            dismiss()
        }
    }

    func dismiss() {
        message = nil
        watchFailure = nil
    }
}
