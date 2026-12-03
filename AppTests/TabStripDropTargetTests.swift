import CoreGraphics
@testable import Kite
import SwiftUI
import Testing

/// DRAGTABS: the slot under the pointer, a reorder's destination (none for the tab's own place), the insertion line's
/// x in the gaps and at the ends, filling one strip's places in the panel's single list, and the motion with Reduce
/// Motion.
struct TabStripDropTargetTests {
    /// Three chips: 10…60, 62…112, 114…200 (2 pt apart).
    private let frames = [
        CGRect(x: 10, y: 6, width: 50, height: 28),
        CGRect(x: 62, y: 6, width: 50, height: 28),
        CGRect(x: 114, y: 6, width: 86, height: 28),
    ]

    @Test func theSlotIsBeforeTheFirstChipWhoseMiddleIsRightOfThePointer() {
        #expect(TabStripDropTarget.slot(forX: 0, chipFrames: frames) == 0)
        #expect(TabStripDropTarget.slot(forX: 34, chipFrames: frames) == 0)
        #expect(TabStripDropTarget.slot(forX: 36, chipFrames: frames) == 1)
        #expect(TabStripDropTarget.slot(forX: 100, chipFrames: frames) == 2)
        #expect(TabStripDropTarget.slot(forX: 158, chipFrames: frames) == 3)
        #expect(TabStripDropTarget.slot(forX: 500, chipFrames: frames) == 3)
        #expect(TabStripDropTarget.slot(forX: 40, chipFrames: []) == 0)
    }

    @Test func aDropOnItsOwnPlaceMovesNothing() {
        #expect(TabStripDropTarget.destination(from: 1, toSlot: 1, count: 3) == nil)
        #expect(TabStripDropTarget.destination(from: 1, toSlot: 2, count: 3) == nil)
        #expect(TabStripDropTarget.destination(from: 1, toSlot: 0, count: 3) == 0)
        #expect(TabStripDropTarget.destination(from: 0, toSlot: 3, count: 3) == 2)
        #expect(TabStripDropTarget.destination(from: 2, toSlot: 0, count: 3) == 0)
        #expect(TabStripDropTarget.destination(from: 0, toSlot: 2, count: 3) == 1)
        #expect(TabStripDropTarget.destination(from: 3, toSlot: 0, count: 3) == nil, "no such tab")
        #expect(TabStripDropTarget.destination(from: 0, toSlot: 4, count: 3) == nil, "no such slot")
    }

    @Test func theLineSitsInTheGapOrHalfAGapBeyondTheEnds() {
        let line = { (slot: Int) in
            TabStripDropTarget.lineX(forSlot: slot, chipFrames: frames, spacing: 2, leadingX: 8)
        }
        #expect(line(0) == 9)
        #expect(line(1) == 61)
        #expect(line(2) == 113)
        #expect(line(3) == 201)
        #expect(line(4) == nil)
        #expect(TabStripDropTarget.lineX(forSlot: 0, chipFrames: [], spacing: 2, leadingX: 8) == 8)
    }

    @Test func fillingReordersOnlyThePickedPlaces() {
        // Panel tabs are lower case, editor-area tabs upper case.
        let all = ["a", "B", "c", "D", "e"]
        let isLower = { (name: String) in name == name.lowercased() }
        #expect(TabStripDropTarget.filling(all, where: isLower, with: ["e", "a", "c"]) == ["e", "B", "a", "D", "c"])
        #expect(TabStripDropTarget.filling(all, where: { !isLower($0) }, with: ["D", "B"]) == ["a", "D", "c", "B", "e"])
        #expect(TabStripDropTarget.filling(all, where: isLower, with: ["a"]) == all, "a wrong count changes nothing")
    }

    @Test func reduceMotionDropsTheSlides() {
        #expect(Motion.tabDropLine(reduceMotion: true) == nil)
        #expect(Motion.tabDrop(reduceMotion: true) == nil)
        #expect(Motion.tabDropLine(reduceMotion: false) != nil)
        #expect(Motion.tabDrop(reduceMotion: false) != nil)
    }
}
