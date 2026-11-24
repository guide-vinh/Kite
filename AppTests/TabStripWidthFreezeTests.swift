import CoreGraphics
@testable import Kite
import Testing

/// UX1-07 and UX1-08: while the pointer is in a tab strip, its slots keep their widths (the Chrome rule).
struct TabStripWidthFreezeTests {
    private typealias Freeze = TabStripWidthFreeze<String>

    private func measured(_ widths: [(String, CGFloat)]) -> Freeze {
        var freeze = Freeze()
        for (id, width) in widths {
            freeze.measured(width, for: id)
        }
        return freeze
    }

    private func widths(_ freeze: Freeze, count: Int, room: CGFloat = 1000) -> [CGFloat?]? {
        freeze.widths(count: count, room: room, spacing: 2, minimumWidth: 60)
    }

    @Test func outsideTheStripWidthsAreNatural() {
        let freeze = measured([("a", 120), ("b", 80)])
        #expect(!freeze.isFrozen)
        #expect(widths(freeze, count: 2) == nil)
    }

    @Test func pointerInsideKeepsWidthsWhenATitleChanges() {
        var freeze = measured([("a", 120), ("b", 80), ("c", 100)])
        freeze.pointerEntered(order: ["a", "b", "c"])
        freeze.measured(200, for: "b") // The title grew; were it natural, "b" would now be wider.
        #expect(widths(freeze, count: 3) == [120, 80, 100])
    }

    @Test func pointerInsideAfterACloseTheNextTabTakesTheClosedSlot() {
        var freeze = measured([("a", 120), ("b", 80), ("c", 100)])
        freeze.pointerEntered(order: ["a", "b", "c"])
        // "a" closes: "b" moves into slot 0 at "a"'s width, so its close button lands where "a"'s was.
        #expect(widths(freeze, count: 2) == [120, 80])
    }

    @Test func aTabOpenedWhileInsideTakesItsNaturalWidth() {
        var freeze = measured([("a", 120)])
        freeze.pointerEntered(order: ["a"])
        #expect(widths(freeze, count: 2) == [120, nil])
    }

    @Test func leavingTheStripReleasesTheWidths() {
        var freeze = measured([("a", 120), ("b", 80)])
        freeze.pointerEntered(order: ["a", "b"])
        freeze.pointerExited()
        #expect(!freeze.isFrozen)
        #expect(widths(freeze, count: 1) == nil)
    }

    @Test func enteringAgainWhileFrozenKeepsTheFirstWidths() {
        var freeze = measured([("a", 120), ("b", 80)])
        freeze.pointerEntered(order: ["a", "b"])
        freeze.measured(90, for: "b")
        freeze.pointerEntered(order: ["a", "b"])
        #expect(widths(freeze, count: 2) == [120, 80])
    }

    @Test func nothingIsFrozenWhileATabIsNotMeasured() {
        var freeze = measured([("a", 120)])
        freeze.pointerEntered(order: ["a", "b"])
        #expect(!freeze.isFrozen)
    }

    @Test func closedTabsAreForgottenOnTheNextEntry() {
        var freeze = measured([("a", 120), ("b", 80)])
        freeze.pointerEntered(order: ["b"])
        #expect(widths(freeze, count: 1) == [80])
    }

    @Test func frozenWidthsThatNoLongerFitAreReleased() {
        var freeze = measured([("a", 120), ("b", 80)])
        freeze.pointerEntered(order: ["a", "b"])
        #expect(widths(freeze, count: 2, room: 202) == [120, 80])
        #expect(widths(freeze, count: 2, room: 201) == nil) // The window got narrower.
        #expect(widths(freeze, count: 3, room: 263) == nil) // A new tab, reckoned at the minimum, does not fit.
        #expect(widths(freeze, count: 3, room: 264) == [120, 80, nil])
    }
}
