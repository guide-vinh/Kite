import Foundation
@testable import ProcessKit
import Testing

/// Splitting read bytes into whole lines with their offsets.
struct ChatLineSplitterTests {
    private static func texts(_ lines: [ChatTranscriptLine]) -> [String] {
        lines.map { String(decoding: $0.bytes, as: UTF8.self) }
    }

    @Test func aPartialLineWaitsForItsEnd() {
        var splitter = ChatLineSplitter(offset: 100, startsInsideLine: false)
        let first = splitter.lines(adding: Data("ab\ncd".utf8))
        #expect(Self.texts(first) == ["ab"])
        #expect(first.map(\.offset) == [100])
        #expect(splitter.lines(adding: Data("e".utf8)).isEmpty)
        let second = splitter.lines(adding: Data("f\n\ngh\n".utf8))
        #expect(Self.texts(second) == ["cdef", "gh"])
        #expect(second.map(\.offset) == [103, 109])
        #expect(splitter.pending.isEmpty)
    }

    @Test func startingInsideALineDropsItsRest() {
        var splitter = ChatLineSplitter(offset: 10, startsInsideLine: true)
        #expect(splitter.lines(adding: Data("xx".utf8)).isEmpty)
        #expect(splitter.firstLineOffset == nil)
        let lines = splitter.lines(adding: Data("x\nyy\nz".utf8))
        #expect(Self.texts(lines) == ["yy"])
        #expect(lines.map(\.offset) == [14])
        #expect(splitter.firstLineOffset == 14)
    }
}
