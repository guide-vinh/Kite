import CoreKit
import Foundation
import os
import Sparkle

/// The real updater: Sparkle's `SPUUpdater` with its standard user interface (the update alert, progress and release
/// notes are Sparkle's own windows). Created only by `AppEnvironment` (`AppEnvironment+Updates`), and only when the
/// build has a feed and a public key; never under tests. Sparkle reads `SUPublicEDKey` from the bundle's Info.plist
/// itself; the feed it loads comes from `UpdateFeedFallbackDelegate` (the `SUFeedURL` feed, or the fallback feed when
/// that one does not load; ADR 2026-12-03 update-feed-fallback).
@MainActor
final class SparkleUpdateChecker: UpdateChecking {
    var canCheckForUpdatesDidChange: (@MainActor (Bool) -> Void)?
    var willRelaunchForUpdate: (@MainActor () -> Void)?
    var shouldPostponeRelaunch: (@MainActor (_ install: @escaping @MainActor () -> Void) -> Bool)?

    private let updater: SPUUpdater
    /// Kept alive with the updater: it shows Sparkle's windows.
    private let userDriver: FeedFallbackUserDriver
    /// Kept alive with the updater, which holds its delegate weakly.
    private let feedDelegate: UpdateFeedFallbackDelegate
    private var observation: NSKeyValueObservation?

    private init(updater: SPUUpdater, userDriver: FeedFallbackUserDriver, feedDelegate: UpdateFeedFallbackDelegate) {
        self.updater = updater
        self.userDriver = userDriver
        self.feedDelegate = feedDelegate
    }

    /// Starts Sparkle for `bundle` with Kite's setting already applied (written before `start()`, so Sparkle's first
    /// schedule follows it and Sparkle never asks for permission itself). Returns nil, logged, when Sparkle refuses to
    /// start (for example an invalid feed or key); the menu item then stays disabled.
    static func started(
        bundle: Bundle, feeds: UpdateFeedFallback, automaticallyChecks: Bool, logger: Logger
    ) -> SparkleUpdateChecker? {
        let feedDelegate = UpdateFeedFallbackDelegate(fallback: feeds, logger: logger)
        let driver = FeedFallbackUserDriver(standard: SPUStandardUserDriver(hostBundle: bundle, delegate: nil)) {
            [weak feedDelegate] error in
            feedDelegate?.shouldHideError(error) ?? false
        }
        let updater = SPUUpdater(
            hostBundle: bundle, applicationBundle: bundle, userDriver: driver, delegate: feedDelegate
        )
        updater.automaticallyChecksForUpdates = automaticallyChecks
        do {
            try updater.start()
        } catch {
            logger.error("Updater did not start: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        let checker = SparkleUpdateChecker(updater: updater, userDriver: driver, feedDelegate: feedDelegate)
        checker.observeCanCheck()
        feedDelegate.willRelaunch = { [weak checker] in
            checker?.willRelaunchForUpdate?()
        }
        feedDelegate.shouldPostponeRelaunch = { [weak checker] install in
            checker?.shouldPostponeRelaunch?(install) ?? false
        }
        return checker
    }

    var canCheckForUpdates: Bool {
        updater.canCheckForUpdates
    }

    var automaticallyChecksForUpdates: Bool {
        get { updater.automaticallyChecksForUpdates }
        set { updater.automaticallyChecksForUpdates = newValue }
    }

    func checkForUpdates() {
        updater.checkForUpdates()
    }

    /// Sparkle changes `canCheckForUpdates` on the main thread (it runs there), so the handler runs on the main actor.
    private func observeCanCheck() {
        observation = updater.observe(\.canCheckForUpdates, options: [.new]) { [weak self] _, change in
            let value = change.newValue ?? false
            MainActor.assumeIsolated {
                self?.canCheckForUpdatesDidChange?(value)
            }
        }
    }
}
