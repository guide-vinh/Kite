import Foundation
@testable import TerminalKit
import Testing

struct TextInputReplacementTests {
    private static let none = NSRange(location: NSNotFound, length: 0)

    private func count(_ replacement: NSRange, cursor: Int, selectionLength: Int = 0, marked: Bool = false) -> Int {
        TextInputReplacement.backspaceCount(
            replacement: replacement,
            selection: NSRange(location: cursor, length: selectionLength),
            hasMarkedText: marked
        )
    }

    @Test func rangeEndingAtTheCursorDeletesItsLength() {
        #expect(count(NSRange(location: 4, length: 1), cursor: 5) == 1)
        #expect(count(NSRange(location: 3, length: 2), cursor: 5) == 2)
    }

    @Test func noReplacementDeletesNothing() {
        #expect(count(Self.none, cursor: 5) == 0)
        #expect(count(NSRange(location: 5, length: 0), cursor: 5) == 0)
    }

    @Test func rangeNotEndingAtTheCursorIsIgnored() {
        #expect(count(NSRange(location: 0, length: 1), cursor: 5) == 0)
        #expect(count(NSRange(location: 5, length: 1), cursor: 5) == 0)
    }

    @Test func markedTextOrASelectionDisablesReplacement() {
        #expect(count(NSRange(location: 4, length: 1), cursor: 5, marked: true) == 0)
        #expect(count(NSRange(location: 4, length: 1), cursor: 5, selectionLength: 2) == 0)
    }

    @Test func overlongRangeIsIgnored() {
        let limit = TextInputReplacement.maximumDeletedCharacters
        #expect(count(NSRange(location: 100 - limit, length: limit), cursor: 100) == limit)
        #expect(count(NSRange(location: 99 - limit, length: limit + 1), cursor: 100) == 0)
    }
}
