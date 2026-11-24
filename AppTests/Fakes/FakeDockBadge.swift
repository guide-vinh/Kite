@testable import Kite

/// Records every count shown on the (fake) Dock icon.
@MainActor
final class FakeDockBadge: DockBadgeShowing {
    private(set) var counts: [Int] = []

    var shown: Int {
        counts.last ?? 0
    }

    func show(count: Int) {
        counts.append(count)
    }
}
