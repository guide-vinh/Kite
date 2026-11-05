import TerminalCore
import Testing

/// `TerminalSelection` (brief T11 A6, TE-IN-09): character, word and line granularity, extending, rectangles and
/// wide characters.
struct SelectionTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    private static func position(_ line: Int, _ column: Int) -> TerminalTextPosition {
        TerminalTextPosition(line: line, column: column)
    }

    private static func reader(columns: Int = 12, rows: Int = 3, _ text: String) -> TerminalBufferReader {
        Probe.reader(Probe.emulator(columns: columns, rows: rows, Input.text(text)))
    }

    private static func text(_ selection: TerminalSelection, _ reader: TerminalBufferReader) -> String {
        TerminalSelectionText.text(of: selection, in: reader)
    }

    @Test func characterDragSelectsBetweenBoundariesBothWays() {
        let reader = Self.reader("hello world")
        var selection = TerminalSelection.begin(at: Self.position(0, 2), granularity: .character, in: reader)
        #expect(selection.isEmpty)
        #expect(selection.columns(onLine: 0) == nil)
        selection.extend(to: Self.position(0, 7), in: reader)
        #expect(!selection.isEmpty)
        #expect(selection.start == Self.position(0, 2))
        #expect(selection.end == Self.position(0, 7))
        #expect(selection.columns(onLine: 0) == 2 ..< 7)
        #expect(Self.text(selection, reader) == "llo w")
        selection.extend(to: Self.position(0, 0), in: reader)
        #expect(selection.start == Self.position(0, 0))
        #expect(selection.end == Self.position(0, 2))
        selection.extend(to: Self.position(0, 2), in: reader)
        #expect(selection.isEmpty)
    }

    @Test func streamCoversWholeLinesBetweenItsEnds() {
        let reader = Self.reader(columns: 6, rows: 3, "aaaaaabbbbbbcccccc")
        var selection = TerminalSelection.begin(at: Self.position(0, 4), granularity: .character, in: reader)
        selection.extend(to: Self.position(2, 2), in: reader)
        #expect(selection.lineRange == 0 ..< 3)
        #expect(selection.columns(onLine: 0) == 4 ..< Int.max)
        #expect(selection.columns(onLine: 0, in: reader) == 4 ..< 6)
        #expect(selection.columns(onLine: 1, in: reader) == 0 ..< 6)
        #expect(selection.columns(onLine: 2, in: reader) == 0 ..< 2)
        #expect(selection.columns(onLine: 3) == nil)
    }

    @Test func doubleClickSelectsAVietnameseWord() {
        let reader = Self.reader(columns: 30, "xin chào Việt Nam")
        let selection = TerminalSelection.begin(at: Self.position(0, 10), granularity: .word, in: reader)
        #expect(selection.start == Self.position(0, 9))
        #expect(selection.end == Self.position(0, 13))
        #expect(Self.text(selection, reader) == "Việt")
    }

    @Test func combiningMarksStayInTheWord() {
        let reader = Self.reader(columns: 20, "a vie\u{302}\u{301}t b")
        let selection = TerminalSelection.begin(at: Self.position(0, 2), granularity: .word, in: reader)
        #expect(Self.text(selection, reader) == "vie\u{302}\u{301}t")
    }

    @Test func wordCharactersJoinPathsAndAddresses() {
        let reader = Self.reader(columns: 50, "cd ~/src/kite-app_1.txt, me@host:22 50%+1")
        let path = TerminalSelection.begin(at: Self.position(0, 8), granularity: .word, in: reader)
        #expect(Self.text(path, reader) == "~/src/kite-app_1.txt")
        let address = TerminalSelection.begin(at: Self.position(0, 26), granularity: .word, in: reader)
        #expect(Self.text(address, reader) == "me@host:22")
        let percent = TerminalSelection.begin(at: Self.position(0, 37), granularity: .word, in: reader)
        #expect(Self.text(percent, reader) == "50%+1")
        #expect(TerminalDefaults.wordCharacters == "_-.~/:@+%")
    }

    @Test func doubleClickOnBlankSelectsTheBlankRun() {
        let reader = Self.reader("a    b")
        let selection = TerminalSelection.begin(at: Self.position(0, 3), granularity: .word, in: reader)
        #expect(selection.start == Self.position(0, 1))
        #expect(selection.end == Self.position(0, 5))
    }

    @Test func doubleClickOnPunctuationSelectsOneCharacter() {
        let reader = Self.reader("f((x))")
        let selection = TerminalSelection.begin(at: Self.position(0, 2), granularity: .word, in: reader)
        #expect(selection.start == Self.position(0, 2))
        #expect(selection.end == Self.position(0, 3))
    }

    @Test func wordContinuesAcrossASoftWrap() {
        // 5 columns: "abc d" | "efghi" | "j".
        let reader = Self.reader(columns: 5, rows: 3, "abc defghij")
        let selection = TerminalSelection.begin(at: Self.position(1, 2), granularity: .word, in: reader)
        #expect(selection.start == Self.position(0, 4))
        #expect(selection.end == Self.position(2, 1))
        #expect(Self.text(selection, reader) == "defghij")
    }

    @Test func wordDoesNotCrossAHardLineEnd() {
        let reader = Probe.reader(Probe.emulator(
            columns: 5,
            rows: 2,
            Input.text("abcde") + Input.crlf + Input.text("fg")
        ))
        let selection = TerminalSelection.begin(at: Self.position(1, 0), granularity: .word, in: reader)
        #expect(selection.start == Self.position(1, 0))
        #expect(selection.end == Self.position(1, 2))
    }

    @Test func clickOnAWideTailSelectsItsHead() {
        let reader = Self.reader("x 中文 y")
        let word = TerminalSelection.begin(at: Self.position(0, 3), granularity: .word, in: reader)
        #expect(word.start == Self.position(0, 2))
        #expect(word.end == Self.position(0, 6))
        #expect(Self.text(word, reader) == "中文")
    }

    @Test func characterBoundaryInsideAWideCharacterTakesItWhole() {
        let reader = Self.reader("a中b")
        var selection = TerminalSelection.begin(at: Self.position(0, 2), granularity: .character, in: reader)
        selection.extend(to: Self.position(0, 4), in: reader)
        #expect(selection.start == Self.position(0, 1))
        #expect(selection.end == Self.position(0, 4))
        selection = TerminalSelection.begin(at: Self.position(0, 0), granularity: .character, in: reader)
        selection.extend(to: Self.position(0, 2), in: reader)
        #expect(selection.end == Self.position(0, 3))
        #expect(Self.text(selection, reader) == "a中")
    }

    @Test func tripleClickSelectsTheWholeWrappedLine() {
        let emulator = Probe.emulator(columns: 5, rows: 4, Input.text("abc defghij") + Input.crlf + Input.text("next"))
        let reader = Probe.reader(emulator)
        let selection = TerminalSelection.begin(at: Self.position(1, 1), granularity: .line, in: reader)
        #expect(selection.start == Self.position(0, 0))
        #expect(selection.end == Self.position(2, 5))
        #expect(Self.text(selection, reader) == "abc defghij")
        let next = TerminalSelection.begin(at: Self.position(3, 4), granularity: .line, in: reader)
        #expect(next.lineRange == 3 ..< 4)
    }

    @Test func extendingAWordSelectionSnapsBothEnds() {
        let reader = Self.reader(columns: 30, "one two three four")
        var selection = TerminalSelection.begin(at: Self.position(0, 5), granularity: .word, in: reader)
        selection.extend(to: Self.position(0, 15), in: reader)
        #expect(Self.text(selection, reader) == "two three four")
        selection.extend(to: Self.position(0, 1), in: reader)
        #expect(Self.text(selection, reader) == "one two")
    }

    @Test func extendingALineSelectionSnapsToWholeLines() {
        let emulator = Probe.emulator(columns: 8, rows: 3, Input.numberedRows(3))
        let reader = Probe.reader(emulator)
        var selection = TerminalSelection.begin(at: Self.position(2, 0), granularity: .line, in: reader)
        selection.extend(to: Self.position(1, 5), in: reader)
        #expect(selection.start == Self.position(1, 0))
        #expect(selection.end == Self.position(2, 8))
        #expect(Self.text(selection, reader) == "2\n3")
    }

    @Test func rectangleKeepsTheSameColumnsOnEveryLine() {
        let reader = Self.reader(columns: 6, rows: 3, "abcdefghijklmnopqr")
        var selection = TerminalSelection.begin(
            at: Self.position(2, 4),
            granularity: .character,
            rectangular: true,
            in: reader
        )
        #expect(selection.isRectangular)
        selection.extend(to: Self.position(0, 1), in: reader)
        #expect(selection.start == Self.position(0, 1))
        #expect(selection.end == Self.position(2, 4))
        for line in 0 ... 2 {
            #expect(selection.columns(onLine: line) == 1 ..< 4)
        }
        #expect(Self.text(selection, reader) == "bcd\nhij\nnop")
        selection.extend(to: Self.position(0, 4), in: reader)
        #expect(selection.isEmpty)
    }

    @Test func rectangularAppliesToCharacterGranularityOnly() {
        let reader = Self.reader("hello")
        let selection = TerminalSelection.begin(
            at: Self.position(0, 1),
            granularity: .word,
            rectangular: true,
            in: reader
        )
        #expect(!selection.isRectangular)
    }

    @Test func positionsAreClampedToTheReader() {
        let reader = Self.reader(columns: 6, rows: 2, "abc")
        var selection = TerminalSelection.begin(at: Self.position(-9, -3), granularity: .character, in: reader)
        #expect(selection.start == Self.position(0, 0))
        selection.extend(to: Self.position(50, 99), in: reader)
        #expect(selection.end == Self.position(1, 6))
    }

    @Test func selectAllCoversScrollbackAndScreen() {
        let emulator = Probe.emulator(columns: 6, rows: 2, Input.numberedRows(4))
        let reader = Probe.reader(emulator)
        let all = TerminalSelection.all(in: reader)
        #expect(all.start == Self.position(0, 0))
        #expect(all.end == Self.position(3, 6))
        #expect(Self.text(all, reader) == "1\n2\n3\n4")
    }

    @Test func wordGrowsAtMostTheCellCapEachWay() {
        let cap = TerminalLimits.maxWordSelectionCells
        #expect(cap == 64 * 1024)
        // 70 soft-wrapped rows of letters: more than the cap before the last cell.
        let columns = TerminalLimits.maxColumns
        let rows = 70
        let emulator = Probe.emulator(
            columns: columns,
            rows: rows,
            Input.text(String(repeating: "a", count: columns * rows))
        )
        let reader = Probe.reader(emulator)
        let last = Self.position(rows - 1, columns - 1)
        let selection = TerminalSelection.begin(at: last, granularity: .word, in: reader)
        let firstCell = columns * rows - 1 - cap
        #expect(selection.start == Self.position(firstCell / columns, firstCell % columns))
        #expect(selection.end == Self.position(rows - 1, columns))
    }
}
