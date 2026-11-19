import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// `SwiftTermSelectionSnapshot.ends(afterLinesTrimmed:)` (brief SEL1): lines dropped off a full scrollback shift the
/// selection's absolute rows up; once its first line is dropped there is nothing left to keep.
struct SwiftTermSelectionSnapshotTests {
    private final class BufferToken {}

    private let token = BufferToken()

    private func snapshot(startRow: Int, endRow: Int, trimmed: Int) -> SwiftTermSelectionSnapshot {
        SwiftTermSelectionSnapshot(
            start: Position(col: 2, row: startRow), end: Position(col: 7, row: endRow), text: "kept",
            linesTrimmed: trimmed, buffer: ObjectIdentifier(token)
        )
    }

    @Test func nothingTrimmedKeepsTheEnds() throws {
        let ends = try #require(snapshot(startRow: 10, endRow: 12, trimmed: 4).ends(afterLinesTrimmed: 4))
        #expect(ends.start == Position(col: 2, row: 10))
        #expect(ends.end == Position(col: 7, row: 12))
    }

    @Test func trimmedLinesShiftBothEndsUp() throws {
        let ends = try #require(snapshot(startRow: 10, endRow: 12, trimmed: 4).ends(afterLinesTrimmed: 7))
        #expect(ends.start == Position(col: 2, row: 7))
        #expect(ends.end == Position(col: 7, row: 9))
    }

    @Test func firstLineAtTheTopSurvivesUntilItIsDropped() {
        #expect(snapshot(startRow: 3, endRow: 5, trimmed: 0).ends(afterLinesTrimmed: 3) != nil)
        #expect(snapshot(startRow: 3, endRow: 5, trimmed: 0).ends(afterLinesTrimmed: 4) == nil)
    }

    @Test func endBeforeStartIsShiftedToo() {
        #expect(snapshot(startRow: 9, endRow: 1, trimmed: 0).ends(afterLinesTrimmed: 2) == nil)
        #expect(snapshot(startRow: 9, endRow: 1, trimmed: 0).ends(afterLinesTrimmed: 1)?.end == Position(
            col: 7,
            row: 0
        ))
    }
}
