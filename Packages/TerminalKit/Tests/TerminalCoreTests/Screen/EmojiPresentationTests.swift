@testable import TerminalCore
import Testing

/// FR-TERM-50: VS16 (U+FE0F) after a text-default emoji makes it 2 cells wide, as Ink's string-width and SwiftTerm
/// count it; VS15 and other bases keep their width. The widened pair reflows, selects, searches and scrolls back
/// like any wide cluster (step 50 X4, defect 3 of `docs/slp/reports/50-peer-x1b.md`).
struct EmojiPresentationTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    private static let ballotBox = "\u{2611}"
    private static let vs16 = "\u{FE0F}"
    private static let vs15 = "\u{FE0E}"
    private static let checked = ballotBox + vs16

    private static func emulator(columns: Int = 20, rows: Int = 3, _ bytes: [UInt8]) -> TerminalEmulator {
        Probe.emulator(columns: columns, rows: rows, bytes)
    }

    private static func characters(_ emulator: TerminalEmulator, row: Int, column: Int) -> String {
        var text = ""
        text.unicodeScalars.append(contentsOf: emulator.screen.characters(atRow: row, column: column))
        return text
    }

    private static func widths(_ emulator: TerminalEmulator, row: Int) -> [TerminalCellWidth] {
        emulator.screen.grid[row].cells.map(\.width)
    }

    @Test func vs16AfterATextDefaultEmojiTakesTwoCells() {
        let emulator = Self.emulator(Input.text(Self.checked + " done"))
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 0, column: 7))
        #expect(Array(Self.widths(emulator, row: 0).prefix(3)) == [.wideHead, .wideTail, .narrow])
        #expect(Self.characters(emulator, row: 0, column: 0) == Self.checked)
        #expect(Self.characters(emulator, row: 0, column: 2) == " ")
    }

    @Test(arguments: [
        ("vs15", ballotBox + vs15 + "x"),
        ("letter", "a" + vs16 + "x"),
        ("wide-emoji", "\u{1F600}" + vs16 + "x"),
    ])
    func otherSequencesKeepTheirWidth(name: String, text: String) {
        let emulator = Self.emulator(Input.text(text))
        let expected = name == "wide-emoji" ? 3 : 2
        #expect(emulator.screen.cursor.column == expected, "\(name)")
    }

    @Test func baseAtTheLastColumnStaysOneCell() {
        let emulator = Self.emulator(columns: 4, Input.text("abc" + Self.checked + "x"))
        #expect(Self.widths(emulator, row: 0)[3] == .narrow)
        #expect(Self.characters(emulator, row: 0, column: 3) == Self.checked)
        #expect(Self.characters(emulator, row: 1, column: 0) == "x")
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 1, column: 1))
    }

    @Test func pairEndingAtTheLastColumnSetsThePendingWrap() {
        let emulator = Self.emulator(columns: 4, Input.text("ab" + Self.checked))
        #expect(Array(Self.widths(emulator, row: 0)) == [.narrow, .narrow, .wideHead, .wideTail])
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 0, column: 3))
        #expect(emulator.screen.isWrapPending)
    }

    @Test func wideCharacterUnderTheNewTailIsBlanked() {
        let emulator = Self.emulator(columns: 6, Input.text("ab中") + Input.cr + Input.text("x" + Self.checked))
        #expect(Array(Self.widths(emulator, row: 0).prefix(4)) == [.narrow, .wideHead, .wideTail, .narrow])
        #expect(Self.characters(emulator, row: 0, column: 3) == " ")
        #expect(emulator.screen.cursor.column == 3)
    }

    @Test func insertModeShiftsTheRowForTheTail() {
        let bytes = Input.text("ab") + Input.cr + Input.csi("4h") + Input.text(Self.checked)
        let emulator = Self.emulator(columns: 6, bytes)
        #expect(Array(Self.widths(emulator, row: 0).prefix(4)) == [.wideHead, .wideTail, .narrow, .narrow])
        #expect(Self.characters(emulator, row: 0, column: 2) == "a")
        #expect(Self.characters(emulator, row: 0, column: 3) == "b")
        #expect(emulator.screen.cursor.column == 2)
    }

    @Test func pairReflowsWholeAndRoundTrips() {
        // 10 columns: `ab☑️cdefgh`, full; at 3 columns the pair cannot share a row with `b`.
        let original = ReflowCheck.emulator(columns: 10, rows: 4, Input.text("ab" + Self.checked + "cdefgh"))
        var emulator = original
        emulator.resize(columns: 3, rows: 4)
        let rows = (0 ..< 4).map { Self.widths(emulator, row: $0) }
        #expect(rows.contains([.wideHead, .wideTail, .narrow]))
        #expect(!rows.contains { $0.first == .wideTail || $0.last == .wideHead })
        emulator.resize(columns: 10, rows: 4)
        ReflowCheck.expectRestored(emulator, original)
    }

    @Test func selectionCopiesTheSequenceOnce() {
        let reader = Probe.reader(Self.emulator(rows: 1, Input.text(Self.checked + " done")))
        let text = TerminalSelectionText.text(of: TerminalSelection.all(in: reader), in: reader)
        #expect(text == Self.checked + " done")
    }

    @Test func searchFindsThePairAsOneCharacter() {
        let reader = Probe.reader(Self.emulator(Input.text("x" + Self.checked + " done")))
        let result = TerminalSearch.search(query: Self.checked + " d", in: reader)
        #expect(result.matches.map(\.cellRanges) == [[LinkInput.cells(0, 1, 5)]])
    }

    @Test func scrollbackKeepsThePair() throws {
        let bytes = Input.text(Self.checked + " done") + Input.crlf + Input.text("one") + Input.crlf
            + Input.text("two") + Input.crlf + Input.text("three")
        let emulator = Self.emulator(columns: 10, rows: 2, bytes)
        let reader = Probe.reader(emulator)
        let first = try #require(reader.line(reader.firstLineNumber))
        #expect(emulator.screen.scrollbackCount == 2)
        #expect(first.width(at: 0) == .wideHead)
        #expect(first.width(at: 1) == .wideTail)
        #expect(Probe.text(of: first) == Self.checked + " done")
    }
}
