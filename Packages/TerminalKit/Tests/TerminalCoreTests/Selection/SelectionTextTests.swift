import TerminalCore
import Testing

/// `TerminalSelectionText` (brief T11 A7, TE-IN-10): soft wraps join, hard breaks are `\n`, trailing blanks are
/// trimmed, wrap padding and wide tails are never copied, clusters stay whole.
struct SelectionTextTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    private static func position(_ line: Int, _ column: Int) -> TerminalTextPosition {
        TerminalTextPosition(line: line, column: column)
    }

    private static func reader(columns: Int, rows: Int, _ bytes: [UInt8]) -> TerminalBufferReader {
        Probe.reader(Probe.emulator(columns: columns, rows: rows, bytes))
    }

    private static func allText(_ reader: TerminalBufferReader) -> String {
        TerminalSelectionText.text(of: TerminalSelection.all(in: reader), in: reader)
    }

    private static func streamText(
        _ reader: TerminalBufferReader,
        from start: TerminalTextPosition,
        to end: TerminalTextPosition,
        rectangular: Bool = false
    ) -> String {
        var selection = TerminalSelection.begin(
            at: start,
            granularity: .character,
            rectangular: rectangular,
            in: reader
        )
        selection.extend(to: end, in: reader)
        return TerminalSelectionText.text(of: selection, in: reader)
    }

    @Test func softWrapJoinsWithoutANewline() {
        // 5 columns: "hello" | " worl" | "d".
        let reader = Self.reader(columns: 5, rows: 3, Input.text("hello world"))
        #expect(Self.allText(reader) == "hello world")
    }

    @Test func softWrappedLineKeepsItsInnerBlanks() {
        // 4 columns: "ab  " | "cd".
        let reader = Self.reader(columns: 4, rows: 2, Input.text("ab  cd"))
        #expect(Self.allText(reader) == "ab  cd")
    }

    @Test func hardBreakIsANewlineAndTrailingBlanksAreTrimmed() {
        let reader = Self.reader(columns: 8, rows: 3, Input.text("ab   ") + Input.crlf + Input.text("c  ") + Input.crlf)
        #expect(Self.allText(reader) == "ab\nc\n")
    }

    @Test func selectionEndingInsideALineKeepsItsBlanks() {
        let reader = Self.reader(columns: 8, rows: 1, Input.text("a   b"))
        #expect(Self.streamText(reader, from: Self.position(0, 0), to: Self.position(0, 3)) == "a  ")
    }

    @Test func selectionEndingAtTheNextLineStartCopiesTheBreak() {
        let reader = Self.reader(columns: 8, rows: 2, Input.text("ab") + Input.crlf + Input.text("cd"))
        #expect(Self.streamText(reader, from: Self.position(0, 1), to: Self.position(1, 0)) == "b\n")
    }

    @Test func wrapPaddingIsNeverCopied() {
        // 4 columns: "abc" + padding | "中".
        let reader = Self.reader(columns: 4, rows: 2, Input.text("abc中"))
        #expect(Self.allText(reader) == "abc中")
        #expect(Self.streamText(reader, from: Self.position(0, 3), to: Self.position(1, 2)) == "中")
    }

    @Test func wideCharacterAtTheEdgeOfTheRangeIsCopiedWhole() {
        let reader = Self.reader(columns: 8, rows: 1, Input.text("a中b"))
        #expect(Self.streamText(reader, from: Self.position(0, 0), to: Self.position(0, 2)) == "a中")
        #expect(Self.streamText(reader, from: Self.position(0, 2), to: Self.position(0, 4)) == "中b")
        #expect(Self.streamText(reader, from: Self.position(0, 1), to: Self.position(0, 3)) == "中")
    }

    @Test func clustersAreCopiedOnceAsStored() {
        let text = "xe\u{301}👍🏽y"
        let reader = Self.reader(columns: 12, rows: 1, Input.text(text))
        let copied = Self.allText(reader)
        #expect(Array(copied.unicodeScalars) == Array(text.unicodeScalars))
    }

    @Test func vietnameseTextIsCopiedUnchanged() {
        let text = "Tiếng Việt có dấu: Nguyễn"
        let reader = Self.reader(columns: 10, rows: 3, Input.text(text))
        #expect(Self.allText(reader) == text)
    }

    @Test func rectangleWidensOverAHalfCoveredWideCharacter() {
        // Row 0 "ab中cd" (中 in columns 2–3), row 1 "abcdef"; the rectangle covers column 3 only.
        let reader = Self.reader(columns: 6, rows: 2, Input.text("ab中cd") + Input.crlf + Input.text("abcdef"))
        let text = Self.streamText(reader, from: Self.position(0, 3), to: Self.position(1, 4), rectangular: true)
        #expect(text == "中\nd")
    }

    @Test func rectangleTrimsEachLineAndAlwaysBreaks() {
        // 5 columns: "a" hard, then "abcdefg" soft-wrapped.
        let reader = Self.reader(columns: 5, rows: 3, Input.text("a") + Input.crlf + Input.text("abcdefg"))
        let text = Self.streamText(reader, from: Self.position(0, 0), to: Self.position(2, 3), rectangular: true)
        #expect(text == "a\nabc\nfg")
    }

    @Test func selectionAcrossScrollbackAndScreen() {
        let bytes = Input.text("first") + Input.crlf + Input.text("second") + Input.crlf + Input.text("third")
        let emulator = Probe.emulator(columns: 8, rows: 2, bytes)
        let reader = Probe.reader(emulator)
        #expect(emulator.scrollbackCount == 1)
        #expect(Self.streamText(reader, from: Self.position(0, 2), to: Self.position(2, 3)) == "rst\nsecond\nthi")
    }

    @Test func emptySelectionCopiesNothing() {
        let reader = Self.reader(columns: 8, rows: 1, Input.text("abc"))
        let selection = TerminalSelection.begin(at: Self.position(0, 1), granularity: .character, in: reader)
        #expect(TerminalSelectionText.text(of: selection, in: reader) == "")
    }

    @Test func linesTheReaderNoLongerHoldsAreSkipped() {
        var emulator = Probe.emulator(columns: 8, rows: 2, lineCap: 2, Input.numberedRows(4))
        let selection = TerminalSelection.all(in: Probe.reader(emulator))
        emulator.feed(Input.crlf + Input.text("5") + Input.crlf + Input.text("6"))
        #expect(TerminalSelectionText.text(of: selection, in: Probe.reader(emulator)) == "3\n4")
    }

    /// `lines` clips to the lines a view shows (T14 Part 2): the clipped part is joined by the same rules, and a
    /// soft wrap cut by the clip ends the text there (no newline after the last line).
    @Test func linesClipTheSelectionToTheGivenLines() {
        // 4 columns: "one" | "two" | "abcd" (soft) | "ef" | "end".
        let bytes = Input.text("one") + Input.crlf + Input.text("two") + Input.crlf + Input.text("abcdef")
            + Input.crlf + Input.text("end")
        let reader = Self.reader(columns: 4, rows: 5, bytes)
        var selection = TerminalSelection.begin(at: Self.position(0, 1), granularity: .character, in: reader)
        selection.extend(to: Self.position(4, 2), in: reader)
        #expect(TerminalSelectionText.text(of: selection, in: reader) == "ne\ntwo\nabcdef\nen")
        #expect(TerminalSelectionText.text(of: selection, in: reader, lines: 1 ..< 3) == "two\nabcd")
        #expect(TerminalSelectionText.text(of: selection, in: reader, lines: 2 ..< 4) == "abcdef")
        #expect(TerminalSelectionText.text(of: selection, in: reader, lines: 5 ..< 9) == "")
    }
}
