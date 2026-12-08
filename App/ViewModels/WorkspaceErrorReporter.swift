import CoreKit
import Foundation
import Observation

/// The single error slot of a workspace: the tree, the git panel, the file details and the watcher report here,
/// and the latest error wins. Shown in the window's error banner until dismissed. The slot keeps the typed error, so
/// the banner words it in the view's language (`message(locale:)`); a watcher failure keeps its `WatchFailure`, so
/// the banner can also offer Retry.
@MainActor
@Observable
final class WorkspaceErrorReporter {
    /// The reported error; `nil` while the slot is empty or holds a watcher failure.
    private(set) var error: (any Error)?
    /// The watcher failure the banner shows (with Retry); `nil` when the message is about something else.
    private(set) var watchFailure: WatchFailure?

    /// The message in the process's language (tests, logs); the banner uses `message(locale:)`.
    var message: String? {
        if let watchFailure {
            return watchFailure.message()
        }
        // process-language: tests only, the banner reads message(locale:)
        return error?.localizedDescription
    }

    /// The message in `locale`'s language; `nil` without one.
    func message(locale: Locale) -> String? {
        if let watchFailure {
            return watchFailure.message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        }
        return error.map { ErrorMessage.text($0, locale: locale) }
    }

    func report(_ error: any Error) {
        self.error = error
        watchFailure = nil
    }

    /// The watcher could not start: replaces the message (a failed Retry reports again, so the banner stays).
    func report(_ failure: WatchFailure) {
        error = nil
        watchFailure = failure
    }

    /// The watcher runs again: the banner goes if it still shows the watcher failure (a later error stays).
    func watchRecovered() {
        if watchFailure != nil {
            dismiss()
        }
    }

    func dismiss() {
        error = nil
        watchFailure = nil
    }
}
