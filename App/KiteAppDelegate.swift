import AppKit
import CoreKit

/// The app delegate SwiftUI creates (`NSApplicationDelegateAdaptor`): asks before quitting with unsaved changes,
/// keeps the hidden alias items (the second keys of View > Bigger and of the Changes tool window, `HiddenMenuAlias`)
/// in the main menu, refreshes the main menu when the keymap preset changes (`MainMenuKeymapRefresher`) and keeps the
/// double-⇧ event monitor installed while the app runs (`DoubleShiftMonitor`), and hands folders and files from the
/// Dock icon or `open -a` to the composition root (`openItems`). `KiteApp` hands it the termination guard, the open
/// handler, the aliases, the refresher and the monitor of its composition root once a window appears.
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

    /// Opens what is dropped on the Dock icon or passed to `open -a`, split into folders and files
    /// (`AppEnvironment.openSystemItems`); `nil` until the first window started. Items that arrive before are kept and
    /// handed over when it is set.
    var openItems: (@MainActor (OpenedItems) -> Void)? {
        didSet {
            if openItems != nil {
                installOpenDocumentsHandler()
            }
            guard let openItems, !pendingItems.isEmpty else {
                return
            }
            let items = pendingItems
            pendingItems = OpenedItems()
            openItems(items)
        }
    }

    /// A click on the Dock icon (`ProjectWindowRouter.reopenApp`): returns whether Kite handled it; `nil` until the
    /// first window started.
    var reopenApp: (@MainActor () -> Bool)?

    /// Splits the system's URLs into folders and files, off the main actor (a fake in tests).
    var classifier: any OpenedItemClassifying = FileManagerOpenedItemClassifier()
    private var pendingItems = OpenedItems()
    private var isOpenDocumentsHandlerInstalled = false

    /// `nil` until the first window started; observes the keymap from then on.
    var keymapMenuRefresher: MainMenuKeymapRefresher?
    /// `nil` until the first window started; installed then, removed when the app terminates.
    var doubleShiftMonitor: DoubleShiftMonitor? {
        didSet {
            oldValue?.remove()
            doubleShiftMonitor?.install()
        }
    }

    /// ⌘` / ⇧⌘` by physical key (`ProjectCycleKeyMonitor`); like `doubleShiftMonitor`, installed from the first window
    /// on and removed when the app terminates.
    var projectCycleKeyMonitor: ProjectCycleKeyMonitor? {
        didSet {
            oldValue?.remove()
            projectCycleKeyMonitor?.install()
        }
    }

    /// ⌘W on the focused tab (`CloseKeyMonitor`); like `projectCycleKeyMonitor`, installed from the first window on and
    /// removed when the app terminates.
    var closeKeyMonitor: CloseKeyMonitor? {
        didSet {
            oldValue?.remove()
            closeKeyMonitor?.install()
        }
    }

    /// A double click on a window's empty top band (`TitlebarDoubleClickMonitor`); like `doubleShiftMonitor`,
    /// installed from the first window on and removed when the app terminates.
    var titlebarDoubleClickMonitor: TitlebarDoubleClickMonitor? {
        didSet {
            oldValue?.remove()
            titlebarDoubleClickMonitor?.install()
        }
    }

    private var menuObservers: [NSObjectProtocol] = []
    /// The `userInfo` key of `NSMenu.didAddItemNotification` holding the new item's index (documented by AppKit).
    private static let menuItemIndexKey = "NSMenuItemIndex"
    private var isReinstallScheduled = false
    #if DEBUG
        /// TESTHOSTSCREEN: keeps the test host's windows off the main display (`LiveCheckWindowPlacer+TestHost`); `nil`
        /// outside the test host.
        private var testHostWindowPlacer: LiveCheckWindowPlacer?
    #endif

    /// Before any scene's window exists: in the test host only, keeps Kite in the background
    /// (`AppActivator.keepTestHostInBackground`) and, Debug only, starts the window placer (once per process).
    func applicationWillFinishLaunching(_: Notification) {
        AppActivator.keepTestHostInBackground()
        #if DEBUG
            let subsystem = Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName
            testHostWindowPlacer = LiveCheckWindowPlacer.installForTestHost(
                environment: ProcessInfo.processInfo.environment,
                logger: LoggerFactory(subsystem: subsystem).logger(for: .app)
            )
        #endif
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let terminationGuard else {
            return .terminateNow
        }
        return terminationGuard.shouldTerminate { [weak sender] shouldQuit in
            sender?.reply(toApplicationShouldTerminate: shouldQuit)
        }
    }

    /// A click on the Dock icon, or `open -a` without a file (FR-PRJ-13). `true` lets the system do what it does by
    /// default: nothing while any window is on screen, Settings included, else a minimised window or Welcome.
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        guard let reopenApp else {
            return true
        }
        return !reopenApp()
    }

    /// From the first window on, Kite answers "open documents" Apple events itself (`handleOpenDocuments`) instead of
    /// AppKit handing them to SwiftUI, which shows a window of a scene for each one — the Welcome window behind the
    /// project window on a warm open (ADR 2026-12-04-document-types). Not before: the launch's own event must reach
    /// SwiftUI, or a launch by a file opens no window at all.
    private func installOpenDocumentsHandler() {
        guard !isOpenDocumentsHandlerInstalled else {
            return
        }
        isOpenDocumentsHandlerInstalled = true
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleOpenDocuments(_:withReplyEvent:)),
            forEventClass: AEEventClass(kCoreEventClass),
            andEventID: AEEventID(kAEOpenDocuments)
        )
    }

    @objc private func handleOpenDocuments(_ event: NSAppleEventDescriptor, withReplyEvent _: NSAppleEventDescriptor) {
        application(NSApp, open: OpenDocumentsEvent.fileURLs(in: event))
    }

    /// A folder or a file dropped on the Dock icon, Finder's "Open With", or `open -a Kite <item>` (the app declares
    /// folders as a type it views and text and source files as a type it edits, never as the default app;
    /// `CFBundleDocumentTypes`).
    func application(_: NSApplication, open urls: [URL]) {
        Task {
            await open(urls)
        }
    }

    /// Folders go the project way (`SystemFolderOpener`), files the single-file way (`FileOpenRouter`, FR-PRJ-11);
    /// before the first window they wait in `pendingItems`. Returns once they are handed over (awaited by tests).
    func open(_ urls: [URL]) async {
        let items = await classifier.classify(urls)
        guard let openItems else {
            pendingItems = pendingItems.appending(items)
            return
        }
        openItems(items)
    }

    /// Removes the double-⇧, ⌘`, ⌘W and title-band double-click event monitors.
    func applicationWillTerminate(_: Notification) {
        doubleShiftMonitor?.remove()
        projectCycleKeyMonitor?.remove()
        closeKeyMonitor?.remove()
        titlebarDoubleClickMonitor?.remove()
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
