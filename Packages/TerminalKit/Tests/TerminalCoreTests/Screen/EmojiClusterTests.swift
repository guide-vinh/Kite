@testable import TerminalCore
import Testing

/// Brief KE-C item 1: a skin tone after an `Emoji_Modifier_Base` joins its cell; a pair of regional indicators is one
/// 2-column flag (a lone indicator stays a cell of its own); as Ink's string-width counts them. The joined cluster
/// selects, searches, reflows and scrolls back as one character.
struct EmojiClusterTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    private static let thumbs = "\u{1F44D}"
    private static let medium = "\u{1F3FD}"
    private static let thumbsMedium = thumbs + medium
    private static let vietnam = "\u{1F1FB}\u{1F1F3}"
    private static let japan = "\u{1F1EF}\u{1F1F5}"
    private static let pointingUp = "\u{261D}"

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

    @Test func skinToneJoinsAWideBase() {
        let emulator = Self.emulator(Input.text(Self.thumbsMedium + "x"))
        #expect(Array(Self.widths(emulator, row: 0).prefix(3)) == [.wideHead, .wideTail, .narrow])
        #expect(Self.characters(emulator, row: 0, column: 0) == Self.thumbsMedium)
        #expect(emulator.screen.cursor.column == 3)
    }

    @Test func skinToneWidensANarrowBase() {
        let emulator = Self.emulator(Input.text(Self.pointingUp + Self.medium + "x"))
        #expect(Array(Self.widths(emulator, row: 0).prefix(3)) == [.wideHead, .wideTail, .narrow])
        #expect(Self.characters(emulator, row: 0, column: 0) == Self.pointingUp + Self.medium)
        #expect(emulator.screen.cursor.column == 3)
    }

    @Test(arguments: [
        ("letter", "a\u{1F3FD}", 3),
        ("not a base", "\u{1F600}\u{1F3FD}", 4),
        ("after a cursor move", "\u{1F44D}\u{1B}[C\u{1F3FD}", 5),
    ])
    func skinToneWithoutABaseTakesItsOwnCell(name: String, text: String, column: Int) {
        let emulator = Self.emulator(Input.text(text))
        #expect(emulator.screen.cursor.column == column, "\(name)")
    }

    @Test func pairOfRegionalIndicatorsIsOneFlag() {
        let emulator = Self.emulator(Input.text(Self.vietnam + Self.japan + "\u{1F1FA}x"))
        #expect(Self.characters(emulator, row: 0, column: 0) == Self.vietnam)
        #expect(Self.characters(emulator, row: 0, column: 2) == Self.japan)
        #expect(Self.characters(emulator, row: 0, column: 4) == "\u{1F1FA}")
        #expect(Self.characters(emulator, row: 0, column: 6) == "x")
        #expect(emulator.screen.cursor.column == 7)
    }

    @Test func flagAtTheLastColumnsSetsThePendingWrapOnce() {
        let emulator = Self.emulator(columns: 4, Input.text("ab" + Self.vietnam + "x"))
        #expect(Self.characters(emulator, row: 0, column: 2) == Self.vietnam)
        #expect(Self.characters(emulator, row: 1, column: 0) == "x")
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 1, column: 1))
    }

    @Test func insertModeShiftsOnceForTheFlag() {
        let bytes = Input.text("ab") + Input.cr + Input.csi("4h") + Input.text(Self.vietnam)
        let emulator = Self.emulator(columns: 6, bytes)
        #expect(Self.characters(emulator, row: 0, column: 0) == Self.vietnam)
        #expect(Self.characters(emulator, row: 0, column: 2) == "a")
        #expect(Self.characters(emulator, row: 0, column: 3) == "b")
    }

    @Test func selectionCopiesEachClusterOnce() {
        let text = Self.thumbsMedium + Self.vietnam + " ok"
        let reader = Probe.reader(Self.emulator(rows: 1, Input.text(text)))
        #expect(TerminalSelectionText.text(of: TerminalSelection.all(in: reader), in: reader) == text)
    }

    @Test func searchFindsAClusterAsOneCharacter() {
        let reader = Probe.reader(Self.emulator(Input.text("x" + Self.thumbsMedium + Self.vietnam + " y")))
        let result = TerminalSearch.search(query: Self.thumbsMedium + Self.vietnam, in: reader)
        #expect(result.matches.map(\.cellRanges) == [[LinkInput.cells(0, 1, 5)]])
    }

    @Test func clustersReflowWholeAndRoundTrip() {
        let original = ReflowCheck.emulator(
            columns: 10, rows: 4, Input.text("ab" + Self.thumbsMedium + Self.vietnam + "cdef")
        )
        var emulator = original
        emulator.resize(columns: 3, rows: 4)
        let rows = (0 ..< 4).map { Self.widths(emulator, row: $0) }
        #expect(!rows.contains { $0.first == .wideTail || $0.last == .wideHead })
        emulator.resize(columns: 10, rows: 4)
        ReflowCheck.expectRestored(emulator, original)
    }
}
