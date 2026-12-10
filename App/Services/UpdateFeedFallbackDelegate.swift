import Foundation
import os
import Sparkle

/// Sparkle's updater delegate for the feed fallback (ADR 2026-12-03 update-feed-fallback). It hands Sparkle the feed of
/// `UpdateFeedFallback` (`feedURLString(for:)`), tells it when an appcast loaded, and when a check ends with the feed
/// not loading, starts the same kind of check again with the other feed. `FeedFallbackUserDriver` asks it before
/// Sparkle's error alert, so a user-initiated check whose fallback then loads shows no error. Only Sparkle fetches
/// feeds. It also passes on Sparkle's relaunch into an installed update (`willRelaunch`, AUTORESUME).
@MainActor
final class UpdateFeedFallbackDelegate: NSObject, SPUUpdaterDelegate {
    private var fallback: UpdateFeedFallback
    private let logger: Logger
    /// Called right before Sparkle quits Kite to relaunch it into the installed update (AUTORESUME).
    var willRelaunch: (@MainActor () -> Void)?
    /// Asked before Sparkle relaunches into the update (UPDATEWAIT); `true` postpones it until `install` runs.
    var shouldPostponeRelaunch: (@MainActor (_ install: @escaping @MainActor () -> Void) -> Bool)?

    init(fallback: UpdateFeedFallback, logger: Logger) {
        self.fallback = fallback
        self.logger = logger
    }

    /// True when Sparkle's alert for `error` must stay hidden: the check runs again with the other feed.
    func shouldHideError(_ error: any Error) -> Bool {
        let hide = fallback.shouldHideError(UpdateCheckFailure(error: error))
        if hide {
            logger.info("Update feed did not load; hiding the error and retrying with the other feed")
        }
        return hide
    }

    func feedURLString(for _: SPUUpdater) -> String? {
        fallback.feedURL.absoluteString
    }

    /// Sparkle calls it on the main thread when the user chose to install and relaunch (UPDATEWAIT), once per update
    /// driver, before `updaterWillRelaunchApplication`; `true` holds the relaunch until `installHandler` runs.
    func updater(
        _: SPUUpdater, shouldPostponeRelaunchForUpdate _: SUAppcastItem,
        untilInvokingBlock installHandler: @escaping () -> Void
    ) -> Bool {
        guard let shouldPostponeRelaunch else {
            return false
        }
        return shouldPostponeRelaunch {
            installHandler() // Sparkle's block, called back on the main actor where Sparkle handed it over.
        }
    }

    /// Sparkle calls it on the main thread once the update is installed and right before it relaunches the app.
    func updaterWillRelaunchApplication(_: SPUUpdater) {
        logger.info("Relaunching into the installed update")
        willRelaunch?()
    }

    func updater(_: SPUUpdater, didFinishLoading _: SUAppcast) {
        fallback.appcastDidLoad()
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
        guard fallback.cycleDidFinish(UpdateCheckFailure(error: error)) else { return }
        let feed = fallback.current == .fallback ? "fallback" : "primary"
        logger.info("Update feed did not load; checking again with the \(feed, privacy: .public) feed")
        // Sparkle ends the session before this call and allows a new check from it (`SPUUpdater.m`).
        switch updateCheck {
        case .updates:
            updater.checkForUpdates()
        case .updatesInBackground:
            updater.checkForUpdatesInBackground()
        case .updateInformation:
            updater.checkForUpdateInformation()
        @unknown default:
            logger.error("Unknown update check kind; not retrying with the other feed")
        }
    }
}
