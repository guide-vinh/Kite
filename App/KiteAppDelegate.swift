import AppKit

/// The app delegate SwiftUI creates (`NSApplicationDelegateAdaptor`): asks before quitting with unsaved changes,
/// keeps the hidden alias items (the second keys of View > Bigger and of the Changes tool window, `HiddenMenuAlias`)
/// in the main menu, refreshes the main menu when the keymap preset changes (`MainMenuKeymapRefresher`) and keeps the
/// double-⇧ event monitor installed while the app runs (`DoubleShiftMonitor`). `KiteApp` hands it the termination
/// guard,
/// the aliases, the refresher and the monitor of its composition root once a window appears.
@MainActor
final class KiteAppDelegate: NSObject, NSApplicationDelegate {
    /// `nil` until the first window started; without it nothing can be dirty, so the app quits at once.
    var terminationGuard: TerminationGuard?
    /// Empty until the first window started; installed into the main menu as soon as they are set, and again whenever
    /// a menu changes (SwiftUI rebuilding a menu drops them).
    var menuAliases: [HiddenMenuAlias] = [] {
        didSet {
            installAliases(in: NSApp.mainMenu)
            observeMenuChanges()
        }
    }

    /// Opens folders dropped on the Dock icon or passed to `open -a` (`AppEnvironment.openFolders`); `nil` until the
    /// first window started. Folders that arrive before are kept and handed over when it is set.
    var openFolders: (@MainActor ([URL]) -> Void)? {
        didSet {
            guard let openFolders, !pendingFolders.isEmpty else {
                return
            }
            let folders = pendingFolders
            pendingFolders = []
            openFolders(folders)
        }
    }

    private var pendingFolders: [URL] = []

    /// `nil` until the first window started; observes the keymap from then on.
    var keymapMenuRefresher: MainMenuKeymapRefresher?
    /// `nil` until the first window started; installed then, removed when the app terminates.
    var doubleShiftMonitor: DoubleShiftMonitor? {
        didSet {
            oldValue?.remove()
            doubleShiftMonitor?.install()
        }
    }

    private var menuObservers: [NSObjectProtocol] = []
    /// The `userInfo` key of `NSMenu.didAddItemNotification` holding the new item's index (documented by AppKit).
    private static let menuItemIndexKey = "NSMenuItemIndex"
    private var isReinstallScheduled = false

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let terminationGuard else {
            return .terminateNow
        }
        return terminationGuard.shouldTerminate { [weak sender] shouldQuit in
            sender?.reply(toApplicationShouldTerminate: shouldQuit)
        }
    }

    /// A folder dropped on the Dock icon, or `open -a Kite <folder>` (the app declares folders as a type it views,
    /// `CFBundleDocumentTypes`).
    func application(_: NSApplication, open urls: [URL]) {
        guard let openFolders else {
            pendingFolders += urls
            return
        }
        openFolders(urls)
    }

    /// Removes the double-⇧ event monitor.
    func applicationWillTerminate(_: Notification) {
        doubleShiftMonitor?.remove()
    }

    /// After every event: puts the aliases back if SwiftUI rebuilt a menu (a no-op while they are in place).
    func applicationDidUpdate(_: Notification) {
        installAliases(in: NSApp.mainMenu)
    }

    /// Puts every alias after its primary item in `menu` (the main menu).
    func installAliases(in menu: NSMenu?) {
        for alias in menuAliases {
            alias.install(in: menu)
        }
    }

    /// A rebuild can also happen without a following event (a keymap refresh while the app is in the background),
    /// so any item added to, removed from or changed in a menu schedules one reinstall (coalesced; a no-op while the
    /// aliases are in place, so their own insertion does not loop).
    private func observeMenuChanges() {
        guard menuObservers.isEmpty, !menuAliases.isEmpty else {
            return
        }
        observeAddedItemsSynchronously()
        let names = [NSMenu.didRemoveItemNotification, NSMenu.didAddItemNotification, NSMenu.didChangeItemNotification]
        menuObservers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.scheduleAliasReinstall()
                }
            }
        }
    }

    /// SwiftUI rebuilds a menu during a key-equivalent search and drops the aliases; a reinstall after the event is too
    /// late for that key press. So every added item is offered to each alias at once, on the posting (main) thread: a
    /// selector observer runs synchronously inside `insertItem`, so when SwiftUI adds a primary item its alias follows
    /// it before AppKit compares the menu's key equivalents.
    private func observeAddedItemsSynchronously() {
        NotificationCenter.default.addObserver(
            self, selector: #selector(menuDidAddItem(_:)), name: NSMenu.didAddItemNotification, object: nil
        )
    }

    @objc private func menuDidAddItem(_ notification: Notification) {
        guard let menu = notification.object as? NSMenu,
              let index = notification.userInfo?[Self.menuItemIndexKey] as? Int
        else {
            return
        }
        for alias in menuAliases {
            alias.menu(menu, didAddItemAt: index, mainMenu: NSApp.mainMenu)
        }
    }

    private func scheduleAliasReinstall() {
        guard !isReinstallScheduled else {
            return
        }
        isReinstallScheduled = true
        Task { @MainActor [weak self] in
            self?.isReinstallScheduled = false
            self?.installAliases(in: NSApp.mainMenu)
        }
    }
}
