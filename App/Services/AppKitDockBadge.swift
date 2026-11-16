import AppKit

/// `DockBadgeShowing` over `NSApp.dockTile`: needs no notification permission.
@MainActor
final class AppKitDockBadge: DockBadgeShowing {
    private var shown = 0

    func show(count: Int) {
        guard count != shown else {
            return
        }
        shown = count
        NSApp.dockTile.badgeLabel = count > 0 ? count.formatted() : nil
    }
}
