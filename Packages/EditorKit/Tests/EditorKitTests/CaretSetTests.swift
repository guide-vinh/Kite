@testable import EditorKit
import Foundation
import Testing

/// The multi-caret model: sorting, merging, the primary caret, ⌥-click toggling.
struct CaretSetTests {
    @Test func caretsAreSortedAndTheLastGivenIsPrimary() {
        let set = CaretSet([Caret(at: 9), Caret(at: 2), Caret(at: 5)])
        #expect(set.carets.map(\.head) == [2, 5, 9])
        #expect(set.primary == Caret(at: 5))
        #expect(set.isMultiple)
    }

    @Test func noCaretsIsOneCaretAtTheStart() {
        let set = CaretSet([])
        #expect(set.carets == [Caret(at: 0)])
        #expect(!set.isMultiple)
    }

    @Test func caretsThatMeetMerge() {
        // Same offset; inside a selection; at a selection's edge; overlapping selections.
        #expect(CaretSet([Caret(at: 3), Caret(at: 3)]).carets == [Caret(at: 3)])
        #expect(CaretSet([Caret(anchor: 2, head: 6), Caret(at: 4)]).carets == [Caret(anchor: 2, head: 6)])
        #expect(CaretSet([Caret(anchor: 2, head: 6), Caret(at: 6)]).carets == [Caret(anchor: 2, head: 6)])
        #expect(CaretSet(ranges: [NSRange(location: 0, length: 4), NSRange(location: 2, length: 4)]).ranges
            == [NSRange(location: 0, length: 6)])
    }

    @Test func selectionsThatOnlyTouchStayApart() {
        let set = CaretSet(ranges: [NSRange(location: 0, length: 3), NSRange(location: 3, length: 2)])
        #expect(set.count == 2)
    }

    @Test func aMergedCaretKeepsThePrimary() {
        let set = CaretSet([Caret(at: 1), Caret(at: 8), Caret(at: 8)], primary: 1)
        #expect(set.count == 2)
        #expect(set.primary == Caret(at: 8))
        #expect(set.primaryIndex == 1)
    }

    @Test func aBackwardSelectionKeepsItsDirectionWhenMerged() {
        let set = CaretSet([Caret(anchor: 5, head: 2), Caret(anchor: 8, head: 4)])
        #expect(set.carets == [Caret(anchor: 8, head: 2)])
    }

    @Test func togglingAddsACaretAsPrimaryOrRemovesAnExtraOne() {
        let one = CaretSet([Caret(at: 4)])
        let two = one.toggling(caretAt: 10)
        #expect(two.carets.map(\.head) == [4, 10])
        #expect(two.primary == Caret(at: 10))
        let three = two.toggling(caretAt: 1)
        #expect(three.carets.map(\.head) == [1, 4, 10])
        #expect(three.primary == Caret(at: 1))
        let removedExtra = three.toggling(caretAt: 4)
        #expect(removedExtra.carets.map(\.head) == [1, 10])
        #expect(removedExtra.primary == Caret(at: 1))
        let removedPrimary = removedExtra.toggling(caretAt: 1)
        #expect(removedPrimary.carets == [Caret(at: 10)])
    }

    @Test func theOnlyCaretIsNeverRemoved() {
        let one = CaretSet([Caret(at: 4)])
        #expect(one.toggling(caretAt: 4) == one)
    }

    @Test func togglingInsideASelectionMergesIntoIt() {
        let set = CaretSet([Caret(anchor: 2, head: 6)]).toggling(caretAt: 4)
        #expect(set.carets == [Caret(anchor: 2, head: 6)])
    }

    @Test func mappingMergesCaretsThatMeetAndKeepsThePrimary() {
        let set = CaretSet([Caret(at: 1), Caret(at: 2), Caret(at: 7)], primary: 2)
        let moved = set.map { Caret(at: max(0, $0.head - 1)) }
        #expect(moved.carets.map(\.head) == [0, 1, 6])
        let atStart = moved.map { _ in Caret(at: 0) }
        #expect(atStart.carets == [Caret(at: 0)])
        #expect(!atStart.isMultiple)
    }

    @Test func collapsingKeepsOnlyThePrimary() {
        let set = CaretSet([Caret(at: 1), Caret(anchor: 3, head: 5), Caret(at: 9)], primary: 1)
        #expect(set.collapsedToPrimary.carets == [Caret(anchor: 3, head: 5)])
    }

    @Test func clampingKeepsCaretsInsideTheText() {
        let set = CaretSet([Caret(at: 2), Caret(anchor: 4, head: 30)]).clamped(toLength: 10)
        #expect(set.ranges == [NSRange(location: 2, length: 0), NSRange(location: 4, length: 6)])
    }
}
