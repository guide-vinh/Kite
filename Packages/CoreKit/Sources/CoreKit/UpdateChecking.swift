/// Checks for new versions of the app (the app's one allowed network use: the release feed and the update download,
/// DECISIONS N1). The app implements it with Sparkle; tests use a fake, so no test touches the network.
///
/// Main-actor isolated: the updater, its menu item and its setting live on the main thread.
@MainActor
public protocol UpdateChecking: AnyObject {
    /// Whether a check can start now (false while a check or an update is already in progress).
    var canCheckForUpdates: Bool { get }

    /// Whether the updater checks the feed on its own schedule. The app's typed setting is the source of truth and
    /// writes it; the updater never asks the user for it.
    var automaticallyChecksForUpdates: Bool { get set }

    /// Called on the main actor with the new value each time `canCheckForUpdates` changes.
    var canCheckForUpdatesDidChange: (@MainActor (Bool) -> Void)? { get set }

    /// Called on the main actor right before the updater quits the app to relaunch it into an installed update, while
    /// everything still runs (the app records what to bring back, AUTORESUME).
    var willRelaunchForUpdate: (@MainActor () -> Void)? { get set }

    /// Asked on the main actor when an installed update is about to quit and relaunch the app (UPDATEWAIT), before
    /// `willRelaunchForUpdate`. `true` postpones the relaunch until the app calls `install` (at most once); `false`
    /// (or no handler) lets it go on now. A relaunch never resumed installs when the app quits, without relaunching.
    var shouldPostponeRelaunch: (@MainActor (_ install: @escaping @MainActor () -> Void) -> Bool)? { get set }

    /// Starts a check the user asked for; the updater shows its own progress and result.
    func checkForUpdates()
}
