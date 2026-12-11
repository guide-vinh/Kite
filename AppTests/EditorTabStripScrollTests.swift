import CoreGraphics
@testable import Kite
import Testing

/// The overflowing editor strip's whole-chip geometry (EDSTRIP): the viewport holds whole chips only, every resting
/// position shows them whole, and a reveal scrolls the least that shows the selected chip.
struct EditorTabStripScrollTests {
    private static let chip: CGFloat = 155
    private static let spacing: CGFloat = 2

    private func scroll(count: Int = 5, room: CGFloat) -> EditorTabStripScroll {
        EditorTabStripScroll(chipWidth: Self.chip, count: count, spacing: Self.spacing, room: room)
    }

    @Test(arguments: [160, 220, 312, 400, 470, 600])
    func theViewportHoldsWholeChipsOnly(room: CGFloat) {
        let strip = scroll(room: room)
        let fitting = Int((room + Self.spacing) / (Self.chip + Self.spacing))
        #expect(strip.viewportWidth == CGFloat(fitting) * Self.chip + CGFloat(fitting - 1) * Self.spacing)
        for first in 0 ... strip.row.maximumFirstIndex {
            let offset = strip.offset(firstIndex: first)
            #expect(strip.isResting(offset: offset))
            #expect(offset.truncatingRemainder(dividingBy: Self.chip + Self.spacing) == 0, "on a chip boundary")
            #expect(offset + strip.viewportWidth <= strip.row.contentWidth + Layout.measureTolerance)
        }
    }

    @Test func aRevealScrollsTheLeast() {
        let strip = scroll(room: 320) // Two chips at a time, positions 0 ... 3.
        #expect(strip.firstIndex(revealing: 1, from: 0) == 0, "shown already")
        #expect(strip.firstIndex(revealing: 4, from: 0) == 3, "comes in at the trailing edge")
        #expect(strip.firstIndex(revealing: 2, from: 0) == 1)
        #expect(strip.firstIndex(revealing: 0, from: 3) == 0, "comes in at the leading edge")
        #expect(strip.firstIndex(revealing: 2, from: 3) == 2)
        #expect(strip.firstIndex(revealing: nil, from: 9) == 3, "kept within range")
        #expect(strip.firstIndex(revealing: 7, from: 1) == 1, "no such chip")
    }

    @Test func betweenRestingPositionsTheStripIsNotResting() {
        let strip = scroll(room: 320)
        #expect(strip.isResting(offset: nil))
        #expect(!strip.isResting(offset: 40))
        #expect(strip.restingFirstIndex(offset: 140) == 1)
        #expect(strip.restingFirstIndex(offset: nil) == 0)
    }

    @Test func theFirstLayoutAnchorRestsOnThePosition() {
        let strip = scroll(room: 320)
        #expect(strip.anchorX(firstIndex: 0) == 0)
        #expect(strip.anchorX(firstIndex: 3) == 1)
        let scrollable = strip.row.contentWidth - strip.viewportWidth
        #expect(abs(strip.anchorX(firstIndex: 1) * scrollable - strip.offset(firstIndex: 1)) < Layout.measureTolerance)
    }
}
