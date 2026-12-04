import AppKit

/// Re-checks which recent project folders still exist when File > Open Recent can be seen (AUDIT3 WL3 / M1): when
/// tracking of the main menu begins (the menu bar is clicked or opened from the keyboard) and when Kite becomes active.
/// Before, only the Welcome window's appearance ran the check, so a folder deleted meanwhile stayed an enabled Open
/// Recent item until Welcome had shown. The check itself is `ProjectPickerViewModel.refreshAvailability()` (the
/// Welcome one; it marks a missing folder unavailable, which disables its menu item); results land in milliseconds,
/// before a submenu is opened. Lives as long as the app (one per environment), so its observers are never removed.
@MainActor
final class RecentProjectsAvailabilityTrigger {
    private let center: NotificationCenter
    private let mainMenu: @MainActor () -> NSMenu?
    private let refresh: @MainActor () async -> Void
    private var observers: [NSObjectProtocol] = []
    /// The latest check (awaited by tests); a new trigger while one runs starts another (the list may have changed).
    private(set) var refreshTask: Task<Void, Never>?

    init(
        center: NotificationCenter = .default,
        mainMenu: @escaping @MainActor () -> NSMenu?,
        refresh: @escaping @MainActor () async -> Void
    ) {
        self.center = center
        self.mainMenu = mainMenu
        self.refresh = refresh
    }

    /// Starts observing (called once a window appears; later calls do nothing) and checks once now, so the menu is
    /// right from launch.
    func start() {
        guard observers.isEmpty else {
            return
        }
        observers.append(center.addObserver(
            forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let menu = (notification.object as? NSMenu).map(ObjectIdentifier.init) // Sendable; menus are not.
            MainActor.assumeIsolated { self?.menuBeganTracking(menu) }
        })
        observers.append(center.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        })
        check()
    }

    /// Tracking of `menu` began: only the main menu (the menu bar) holds Open Recent; context menus are ignored.
    func menuBeganTracking(_ menu: NSMenu?) {
        menuBeganTracking(menu.map(ObjectIdentifier.init))
    }

    private func menuBeganTracking(_ menu: ObjectIdentifier?) {
        guard let menu, let main = mainMenu(), menu == ObjectIdentifier(main) else {
            return
        }
        check()
    }

    private func check() {
        let refresh = refresh
        refreshTask = Task { @MainActor in
            await refresh()
        }
    }
}
