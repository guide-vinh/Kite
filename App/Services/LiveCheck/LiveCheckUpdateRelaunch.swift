#if DEBUG
    import AppKit

    /// The live-check hook's `updateRelaunch` (UPDATEWAIT, AUTORESUME; Debug builds only, compiled out of Release): the
    /// steps Sparkle runs after "Install and Relaunch" (`SPUInstallerDriver installWithToolAndRelaunch:`), with nothing
    /// downloaded or installed. First the app's postpone question (`UpdatesViewModel.shouldPostponeRelaunch`, as
    /// `updater(_:shouldPostponeRelaunchForUpdate:untilInvokingBlock:)`); when it holds the relaunch, the rest waits
    /// for its install handler. Then the relaunch notice (`willRelaunchForUpdate`, as `updaterWillRelaunchApplication`)
    /// and a normal quit (Sparkle's installer sends a quit Apple event, so Kite's quit questions apply). The harness
    /// launches the copy again, as Sparkle's installer would. `checkForUpdates` starts a real check instead
    /// (SPARKLEINSTALL: the copy's local feed, the real download, install and relaunch).
    @MainActor
    struct LiveCheckUpdateRelaunch {
        let updates: UpdatesViewModel
        /// Quits the app from the run loop, as Sparkle's quit Apple event arrives: a quit question's modal wait inside
        /// a main-actor job would never let the question's own task run. Tests pass their own.
        var quit: @MainActor () -> Void = {
            NSApp.perform(#selector(NSApplication.terminate(_:)), with: nil, afterDelay: 0)
        }

        func run() -> LiveCheckHookReply {
            let updates = updates
            let quit = quit
            let install: @MainActor () -> Void = {
                updates.willRelaunchForUpdate?()
                quit()
            }
            guard updates.shouldPostponeRelaunch?(install) == true else {
                install()
                return LiveCheckHookReply(isDone: true, detail: "relaunching now")
            }
            return LiveCheckHookReply(isDone: true, detail: "relaunch held by the app")
        }

        /// SPARKLEINSTALL: Check for Updates… of the real updater, as the menu item runs it; not done without an
        /// updater (a copy without a feed and key) or while a check is under way.
        func checkForUpdates() -> LiveCheckHookReply {
            guard updates.canCheckForUpdates else {
                return LiveCheckHookReply(isDone: false, detail: "no updater, or a check is under way")
            }
            updates.checkForUpdates()
            return LiveCheckHookReply(isDone: true, detail: "checking for updates")
        }
    }
#endif
