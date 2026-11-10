@testable import EditorKit
import Foundation
import Testing

/// Select Next Occurrence (pure).
struct OccurrenceSelectorTests {
    private let text: NSString = "let item = item + Item\nitem.items = item"

    @Test func aCaretInAWordSelectsTheWord() {
        let next = OccurrenceSelector.selectNext(in: text, carets: CaretSet([Caret(at: 13)]))
        #expect(next?.ranges == [NSRange(location: 11, length: 4)])
        let atEnd = OccurrenceSelector.selectNext(in: text, carets: CaretSet([Caret(at: 8)]))
        #expect(atEnd?.ranges == [NSRange(location: 4, length: 4)], "a caret right after a word")
    }

    @Test func noWordAtTheCaretChangesNothing() {
        #expect(OccurrenceSelector.selectNext(in: "a  = b", carets: CaretSet([Caret(at: 3)])) == nil)
    }

    @Test func aSelectionAddsTheNextCaseSensitiveOccurrenceAsPrimary() throws {
        let first = CaretSet([Caret(range: NSRange(location: 4, length: 4))])
        let second = try #require(OccurrenceSelector.selectNext(in: text, carets: first))
        #expect(second.ranges == [NSRange(location: 4, length: 4), NSRange(location: 11, length: 4)])
        #expect(second.primary.range == NSRange(location: 11, length: 4))
        let third = try #require(OccurrenceSelector.selectNext(in: text, carets: second))
        #expect(third.primary.range == NSRange(location: 23, length: 4), "\"Item\" is skipped (case-sensitive)")
    }

    @Test func theSearchWrapsAroundAndSkipsSelectedOnes() throws {
        let ranges = [NSRange(location: 11, length: 4), NSRange(location: 23, length: 4),
                      NSRange(location: 28, length: 4), NSRange(location: 36, length: 4)]
        let carets = CaretSet(ranges: ranges, primary: 3)
        let next = try #require(OccurrenceSelector.selectNext(in: text, carets: carets))
        #expect(next.primary.range == NSRange(location: 4, length: 4), "wrapped to the start")
        #expect(next.count == 5)
    }

    @Test func nothingIsLeftOnceEveryOccurrenceIsSelected() {
        let all = [4, 11, 23, 28, 36].map { NSRange(location: $0, length: 4) }
        #expect(OccurrenceSelector.selectNext(in: text, carets: CaretSet(ranges: all)) == nil)
        let single: NSString = "only one"
        #expect(OccurrenceSelector.selectNext(in: single, carets: CaretSet(ranges: [NSRange(location: 0, length: 4)]))
            == nil)
    }

    @Test func overlappingOccurrencesAreSkipped() throws {
        let carets = CaretSet(ranges: [NSRange(location: 0, length: 2)])
        let next = try #require(OccurrenceSelector.selectNext(in: "aaaa", carets: carets))
        #expect(next.ranges == [NSRange(location: 0, length: 2), NSRange(location: 2, length: 2)])
        #expect(OccurrenceSelector.selectNext(in: "aaaa", carets: next) == nil)
    }
}
