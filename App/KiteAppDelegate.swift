import AppKit

/// The app delegate SwiftUI creates (`NSApplicationDelegateAdaptor`): asks before quitting with unsaved changes,
/// keeps the hidden View > Bigger alias item in the main menu (`CodeFontBiggerAlias`) and refreshes the main menu
/// when the keymap preset changes (`MainMenuKeymapRefresher`). `KiteApp` hands it the termination guard, the alias
/// and the refresher of its composition root once a window appears.
@MainActor
final class KiteAppDelegate: NSObject, NSApplicationDelegate {
    /// `nil` until the first window started; without it nothing can be dirty, so the app quits at once.
    var terminationGuard: TerminationGuard?
    /// `nil` until the first window started; installed into the main menu as soon as it is set, and again whenever
    /// a menu changes (SwiftUI rebuilding the View menu drops it).
    var codeFontBiggerAlias: CodeFontBiggerAlias? {
        didSet {
            codeFontBiggerAlias?.install(in: NSApp.mainMenu)
            observeMenuChanges()
        }
    }

    /// `nil` until the first window started; observes the keymap from then on.
    var keymapMenuRefresher: MainMenuKeymapRefresher?

    private var menuObservers: [NSObjectProtocol] = []
    private var isReinstallScheduled = false

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let terminationGuard else {
            return .terminateNow
        }
        return terminationGuard.shouldTerminate { [weak sender] shouldQuit in
            sender?.reply(toApplicationShouldTerminate: shouldQuit)
        }
    }

    /// After every event: puts the alias back if SwiftUI rebuilt the View menu (a no-op while it is in place).
    func applicationDidUpdate(_: Notification) {
        codeFontBiggerAlias?.install(in: NSApp.mainMenu)
    }

    /// A rebuild can also happen without a following event (a keymap refresh while the app is in the background),
    /// so any item added to, removed from or changed in a menu schedules one reinstall (coalesced; a no-op while the
    /// alias is in place, so its own insertion does not loop).
    private func observeMenuChanges() {
        guard menuObservers.isEmpty else {
            return
        }
        let names = [NSMenu.didRemoveItemNotification, NSMenu.didAddItemNotification, NSMenu.didChangeItemNotification]
        menuObservers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.scheduleAliasReinstall()
                }
            }
        }
    }

    private func scheduleAliasReinstall() {
        guard !isReinstallScheduled else {
            return
        }
        isReinstallScheduled = true
        Task { @MainActor [weak self] in
            self?.isReinstallScheduled = false
            self?.codeFontBiggerAlias?.install(in: NSApp.mainMenu)
        }
    }
}
