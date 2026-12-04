import CoreGraphics
import Foundation
@testable import Kite
import Testing

/// Audit 0.1.10 D2: the editor strip's "»" menu lists the chips out of view, and the strip scrolls its active chip
/// into view when it starts to overflow.
struct EditorTabStripVisibilityTests {
    private let ids = (0 ..< 4).map { _ in UUID() }

    /// Four 150 pt chips 2 pt apart in a strip 720 pt wide minus its buttons (a 320 pt viewport), scrolled by `offset`.
    private func frames(offset: CGFloat) -> [UUID: ClosedRange<CGFloat>] {
        Dictionary(uniqueKeysWithValues: ids.enumerated().map { index, id in
            let minX = CGFloat(index) * 152 - offset
            return (id, minX ... minX + 150)
        })
    }

    private func hidden(offset: CGFloat, viewport: CGFloat) -> [UUID] {
        EditorTabStripVisibility.hidden(order: ids, frames: frames(offset: offset), viewport: viewport)
    }

    @Test func listsTheChipsOutOfViewInOrder() {
        #expect(hidden(offset: 0, viewport: 320) == [ids[2], ids[3]])
        #expect(hidden(offset: 288, viewport: 320) == [ids[0], ids[1]])
        #expect(hidden(offset: 0, viewport: 700).isEmpty)
    }

    @Test func aChipCutAtAnEdgeIsHiddenAndRoundingIsNot() {
        #expect(hidden(offset: 100, viewport: 320).contains(ids[0]))
        #expect(!hidden(offset: 0.5, viewport: 320).contains(ids[0]))
        #expect(EditorTabStripVisibility.hidden(order: ids, frames: [:], viewport: 320).isEmpty, "not laid out yet")
    }

    @Test func theRevealKeyChangesWhenTheStripStartsToOverflow() {
        let layout = { (available: CGFloat) in
            TerminalTabStripLayout(
                available: available, count: 4, minimumTabWidth: 120, maximumTabWidth: 200, newTabWidth: 0, spacing: 2
            )
        }
        let wide = EditorTabStripReveal(active: ids[2], layout: layout(900), count: 4, available: 900)
        let narrow = EditorTabStripReveal(active: ids[2], layout: layout(320), count: 4, available: 320)
        #expect(!wide.layout.tabsOverflow)
        #expect(narrow.layout.tabsOverflow)
        #expect(wide != narrow, "same active tab: the strip scrolls it into view again")
    }
}
