import Foundation
import Observation

/// The app-wide slot for settings errors: one instance, built in `AppEnvironment` and handed to every window's view
/// model. The settings store reports here through `deliver(_:)`; a project window's and the Welcome window's banner
/// show `message` when the window has no error of its own. The latest error wins until dismissed.
@MainActor
@Observable
final class SettingsErrorCenter {
    private(set) var error: SettingsError?
    /// Keys already reported as unreadable. Such a value stays unreadable (every read reports it again) until it is
    /// overwritten, so it is shown once per run; a dismissed banner does not come back on the next read.
    @ObservationIgnored private var reportedUnreadableKeys: Set<String> = []

    /// The message in the process's language (tests); the banners read `message(locale:)`.
    var message: String? {
        // process-language: tests only
        error?.errorDescription
    }

    /// `message` in `locale`'s language (the banner's `\.locale`).
    func message(locale: Locale) -> String? {
        error?.message(locale: locale)
    }

    func report(_ error: SettingsError) {
        if case let .unreadable(key) = error, !reportedUnreadableKeys.insert(key).inserted {
            return
        }
        self.error = error
    }

    func dismiss() {
        error = nil
    }

    /// The settings store's failure sink; callable from any thread. On the main thread the error is reported before
    /// this returns (deterministic for callers on the main actor, e.g. view models and tests); from another thread it
    /// is reported on the main actor shortly after.
    nonisolated func deliver(_ error: SettingsError) {
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                report(error)
            }
        } else {
            Task { @MainActor in
                self.report(error)
            }
        }
    }
}
