#if DEBUG
    import Foundation
    @testable import Kite
    import Testing

    /// SPARKLEINSTALL: the live-check hook's Check for Updates… runs the updater's own user-initiated check, and is not
    /// done when there is no updater or a check is under way.
    @MainActor
    struct LiveCheckUpdateCheckTests {
        @Test func checksThroughTheUpdater() {
            let checker = FakeUpdateChecker()
            let hook = LiveCheckUpdateRelaunch(updates: UpdatesViewModel(store: FakeSettingsStore(), checker: checker))
            let reply = hook.checkForUpdates()
            #expect(reply.isDone)
            #expect(checker.checkCount == 1)
        }

        @Test func isNotDoneWhileTheUpdaterCannotCheck() {
            let checker = FakeUpdateChecker(canCheckForUpdates: false)
            let hook = LiveCheckUpdateRelaunch(updates: UpdatesViewModel(store: FakeSettingsStore(), checker: checker))
            #expect(!hook.checkForUpdates().isDone)
            #expect(checker.checkCount == 0)
        }

        @Test func isNotDoneWithoutAnUpdater() {
            let hook = LiveCheckUpdateRelaunch(updates: UpdatesViewModel(store: FakeSettingsStore(), checker: nil))
            #expect(!hook.checkForUpdates().isDone)
        }
    }
#endif
