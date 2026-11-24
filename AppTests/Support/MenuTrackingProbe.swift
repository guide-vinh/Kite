import AppKit
import Testing

/// Watches for the next menu that starts tracking (a pop-up or context menu opened by a real click), records when it
/// opened and what it lists, then picks an item or closes it. A tracking menu runs its
/// own run loop inside the click's `NSApp.sendEvent`, so the probe acts from that loop (`perform(_:with:afterDelay:
/// inModes:)` in the event tracking mode) and the click's call returns once the menu has closed.
@MainActor
final class MenuTrackingProbe: NSObject {
    /// How long the menu stays open before the probe acts.
    private static let holdOpen: TimeInterval = 0.2

    /// One item as the menu showed it.
    struct Item: Equatable {
        let title: String
        let isEnabled: Bool
        let isChecked: Bool
    }

    /// When the menu began tracking (`ProcessInfo.systemUptime`); `nil`: no menu opened.
    private(set) var openedAt: TimeInterval?
    private(set) var items: [Item] = []
    /// The title of the item to pick; `nil`: close the menu without picking.
    var pick: String?
    private var observer: (any NSObjectProtocol)?
    private var menu: NSMenu?

    func start() {
        observer = NotificationCenter.default.addObserver(
            forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil
        ) { [weak self] note in
            // Posted on the main thread by the menu that starts tracking there.
            nonisolated(unsafe) let menu = note.object as? NSMenu
            MainActor.assumeIsolated {
                self?.began(menu)
            }
        }
    }

    func stop() {
        observer.map(NotificationCenter.default.removeObserver)
        observer = nil
    }

    private func began(_ menu: NSMenu?) {
        guard openedAt == nil, let menu else {
            return
        }
        openedAt = ProcessInfo.processInfo.systemUptime
        self.menu = menu
        items = menu.items.filter { !$0.isSeparatorItem }.map {
            Item(title: $0.title, isEnabled: $0.isEnabled, isChecked: $0.state == .on)
        }
        perform(#selector(finish), with: nil, afterDelay: Self.holdOpen, inModes: [.eventTracking, .default])
    }

    @objc private func finish() {
        guard let menu else {
            return
        }
        if let pick, let index = menu.items.firstIndex(where: { $0.title == pick }) {
            menu.performActionForItem(at: index)
        }
        menu.cancelTracking()
    }
}
