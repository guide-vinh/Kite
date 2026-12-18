import CoreKit
import Foundation
import os

/// The updater of the composition root (DECISIONS N1: the app's one allowed network use is Sparkle's feed and update
/// download). The real updater starts only outside tests and only when the build has both a feed URL and a public key
/// (Release with the key pasted in `project.yml`); otherwise there is none, and Check for Updates… stays disabled.
extension AppEnvironment {
    /// The updates view model over the real updater when this build may have one.
    static func updates(
        bundle: Bundle, isUnderTest: Bool, store: any SettingsStore, logger: Logger
    ) -> UpdatesViewModel {
        let configuration = UpdateFeedConfiguration(
            infoDictionary: bundle.infoDictionary ?? [:], allowsLoopbackFeed: allowsLoopbackFeed(bundle: bundle)
        )
        let checker = updateChecker(
            configuration: configuration,
            isUnderTest: isUnderTest,
            automaticallyChecks: store.value(for: AppSettings.checksForUpdatesAutomatically),
            logger: logger
        ) { automaticallyChecks in
            configuration.feeds.flatMap { feeds in
                SparkleUpdateChecker.started(
                    bundle: bundle, feeds: feeds, automaticallyChecks: automaticallyChecks, logger: logger
                )
            }
        }
        return UpdatesViewModel(store: store, checker: checker)
    }

    /// Calls `makeChecker` (with the stored setting) only outside tests and with a complete feed configuration.
    static func updateChecker(
        configuration: UpdateFeedConfiguration,
        isUnderTest: Bool,
        automaticallyChecks: Bool,
        logger: Logger,
        makeChecker: (Bool) -> (any UpdateChecking)?
    ) -> (any UpdateChecking)? {
        if isUnderTest {
            logger.info("Running under tests: no updater")
            return nil
        }
        guard configuration.isComplete else {
            logger.info("No update feed or public key in this build: no updater")
            return nil
        }
        return makeChecker(automaticallyChecks)
    }

    /// A feed on the loopback address is taken only by the live-check copy of a Debug build (ADR 2026-12-05
    /// local-feed-for-the-copy): the harness serves it on this Mac and installs a real update from it. Never in
    /// Release.
    static func allowsLoopbackFeed(bundle: Bundle) -> Bool {
        #if DEBUG
            bundle.bundleIdentifier.map(LiveCheckHookPolicy.isCopy(bundleID:)) ?? false
        #else
            false
        #endif
    }
}
