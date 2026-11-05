@testable import TerminalCore
import Testing

/// `TerminalSearch` (brief T12 A4, TE-IN-12): literal matching over logical lines, case, diacritics, wraps, wide
/// characters, order, cap, cancellation, the alternate screen.
struct SearchTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    private static func reader(_ bytes: [UInt8], columns: Int = 20, rows: Int = 3) -> TerminalBufferReader {
        Probe.reader(Probe.emulator(columns: columns, rows: rows, bytes))
    }

    private static func ranges(
        _ query: String,
        caseSensitive: Bool = false,
        in reader: TerminalBufferReader
    ) -> [[Range<TerminalTextPosition>]] {
        TerminalSearch.search(query: query, options: TerminalSearchOptions(caseSensitive: caseSensitive), in: reader)
            .matches.map(\.cellRanges)
    }

    @Test func plainMatchesWithStartAndExclusiveEnd() throws {
        let reader = Self.reader(Input.text("one two one"))
        let result = TerminalSearch.search(query: "one", in: reader)
        #expect(!result.isTruncated)
        #expect(!result.isCancelled)
        #expect(result.matches.map(\.cellRanges) == [[LinkInput.cells(0, 0, 3)], [LinkInput.cells(0, 8, 11)]])
        let last = try #require(result.matches.last)
        #expect(last.start == TerminalTextPosition(line: 0, column: 8))
        #expect(last.end == TerminalTextPosition(line: 0, column: 11))
    }

    @Test func caseInsensitiveByDefaultAndCaseSensitiveOnRequest() {
        let reader = Self.reader(Input.text("Kite kite KITE"))
        #expect(Self.ranges("kite", in: reader).count == 3)
        #expect(Self.ranges("kite", caseSensitive: true, in: reader) == [[LinkInput.cells(0, 5, 9)]])
        #expect(Self.ranges("KITE", caseSensitive: true, in: reader) == [[LinkInput.cells(0, 10, 14)]])
    }

    @Test func vietnameseKeepsDiacritics() {
        let reader = Self.reader(Input.text("a ă â Ă Â ệ"))
        #expect(Self.ranges("a", in: reader) == [[LinkInput.cells(0, 0, 1)]])
        #expect(Self.ranges("ă", in: reader) == [[LinkInput.cells(0, 2, 3)], [LinkInput.cells(0, 6, 7)]])
        #expect(Self.ranges("Â", in: reader) == [[LinkInput.cells(0, 4, 5)], [LinkInput.cells(0, 8, 9)]])
        #expect(Self.ranges("Ă", caseSensitive: true, in: reader) == [[LinkInput.cells(0, 6, 7)]])
        // A decomposed query (e + circumflex + dot below) matches the precomposed cell.
        #expect(Self.ranges("e\u{302}\u{323}", in: reader) == [[LinkInput.cells(0, 10, 11)]])
        #expect(Self.ranges("e", in: reader).isEmpty)
    }

    @Test func matchAcrossASoftWrapMapsToBothRows() throws {
        let reader = Self.reader(Input.text("abcdefgh"), columns: 5)
        let match = try #require(TerminalSearch.search(query: "def", in: reader).matches.first)
        #expect(match.cellRanges == [LinkInput.cells(0, 3, 5), LinkInput.cells(1, 0, 1)])
        #expect(match.start == TerminalTextPosition(line: 0, column: 3))
        #expect(match.end == TerminalTextPosition(line: 1, column: 1))
    }

    @Test func noMatchAcrossAHardLineBreak() {
        let reader = Self.reader(Input.text("abc") + Input.crlf + Input.text("def"))
        #expect(Self.ranges("cd", in: reader).isEmpty)
        #expect(Self.ranges("c d", in: reader).isEmpty)
        #expect(Self.ranges("c ", in: reader).isEmpty)
    }

    @Test func wideCharacterAndClusterAreOneCharacter() {
        let reader = Self.reader(Input.text("x中文e\u{301}y"))
        #expect(Self.ranges("中文", in: reader) == [[LinkInput.cells(0, 1, 5)]])
        #expect(Self.ranges("文é", in: reader) == [[LinkInput.cells(0, 3, 6)]])
        #expect(Self.ranges("x中", in: reader) == [[LinkInput.cells(0, 0, 3)]])
    }

    @Test func wideCharacterWrappedPastPaddingIsFound() {
        // "abc" + 中 at 4 columns: 中 wraps to row 1, leaving wrap padding in row 0's last column.
        let reader = Self.reader(Input.text("abc中d"), columns: 4)
        #expect(Self.ranges("c中", in: reader) == [[LinkInput.cells(0, 2, 3), LinkInput.cells(1, 0, 2)]])
        #expect(Self.ranges("c 中", in: reader).isEmpty)
    }

    @Test func occurrencesDoNotOverlap() {
        let reader = Self.reader(Input.text("aaa aaaa"))
        #expect(Self.ranges("aa", in: reader) == [
            [LinkInput.cells(0, 0, 2)], [LinkInput.cells(0, 4, 6)], [LinkInput.cells(0, 6, 8)],
        ])
    }

    @Test func scrollbackComesBeforeTheScreen() {
        let bytes = Input.text("hit 1") + Input.crlf + Input.text("x") + Input.crlf + Input.text("hit 2") +
            Input.crlf + Input.text("hit 3")
        let reader = Self.reader(bytes, rows: 2)
        #expect(reader.screenFirstLine == 2)
        let lines = TerminalSearch.search(query: "hit", in: reader).matches.map(\.start.line)
        #expect(lines == [0, 2, 3])
    }

    @Test func capSetsIsTruncated() {
        let reader = Self.reader(Input.text("ab ab ab ab"))
        let capped = TerminalSearch.search(query: "ab", in: reader, cap: 3)
        #expect(capped.matches.count == 3)
        #expect(capped.isTruncated)
        let exact = TerminalSearch.search(query: "ab", in: reader, cap: 4)
        #expect(exact.matches.count == 4)
        #expect(!exact.isTruncated)
        #expect(TerminalLimits.maxFindMatches == 10000)
    }

    @Test func cancellationStopsEarly() {
        let reader = Self.reader(Input.numberedRows(9), columns: 4, rows: 9)
        var checks = 0
        let result = TerminalSearch.search(query: "1", in: reader) {
            checks += 1
            return checks <= 2
        }
        #expect(checks == 3)
        #expect(result.isCancelled)
        #expect(result.matches.map(\.start.line) == [0])
    }

    @Test func shouldContinueIsCheckedOncePerRow() {
        let reader = Self.reader(Input.numberedRows(9), columns: 4, rows: 9)
        var checks = 0
        let result = TerminalSearch.search(query: "9", in: reader) {
            checks += 1
            return true
        }
        #expect(checks == reader.lineRange.count)
        #expect(result.matches.count == 1)
    }

    @Test func emptyQueryFindsNothing() {
        #expect(TerminalSearch.search(query: "", in: Self.reader(Input.text("abc"))) == .empty)
    }

    @Test func alternateScreenSearchesOnlyItsRows() {
        var emulator = Probe.emulator(columns: 6, rows: 2, Input.text("find") + Input.crlf + Input.numberedRows(3))
        emulator.feed(Input.csi("?1049h") + Input.csi("H") + Input.text("find"))
        let reader = Probe.reader(emulator)
        #expect(reader.isAlternateScreen)
        let lines = TerminalSearch.search(query: "find", in: reader).matches.map(\.start.line)
        #expect(lines == [reader.screenFirstLine])
    }
}
