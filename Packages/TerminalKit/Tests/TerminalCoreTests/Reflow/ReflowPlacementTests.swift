@testable import TerminalCore
import Testing

/// Where reflowed rows go (brief T13 items 1, 2, 5, 8): styles and links across wrap points, lines spanning the
/// scrollback and the grid, pull-back on widening, the alternate screen, and rows changed with or without columns.
struct ReflowPlacementTests {
    private typealias Input = ScreenInput

    @Test func styleAndLinkRunsCrossWrapPointsInGridAndScrollback() {
        let bytes = Input.csi("1;31m") + Input.text("hello world") + Input.csi("0m") + Input.text(" ")
            + OSCInput.st("8;;https://example.test/a") + Input.text("click here please")
            + OSCInput.st("8;;") + Input.text(" end")
        let original = ReflowCheck.emulator(columns: 40, rows: 3, bytes)
        var emulator = original
        emulator.resize(columns: 8, rows: 3)
        ReflowCheck.golden(emulator, "reflow-style-and-link-runs")
        #expect(emulator.screen.scrollbackCount > 0)
        emulator.resize(columns: 40, rows: 3)
        // The link's first part went to the scrollback and came back: it rejoins the part that stayed, same id.
        ReflowCheck.expectRestored(emulator, original)
        #expect(emulator.screen.droppedHyperlinkCount == 0 && emulator.screen.droppedStyleCount == 0)
    }

    @Test func styleAndLinkKeepTheirIDsWhileTheyStayOnTheScreen() {
        let bytes = Input.csi("4m") + OSCInput.st("8;id=x;https://example.test/b") + Input.text("abcdefgh")
            + OSCInput.st("8;;") + Input.csi("0m")
        let original = ReflowCheck.emulator(columns: 10, rows: 4, bytes)
        var emulator = original
        emulator.resize(columns: 3, rows: 4)
        #expect(emulator.screen.scrollbackCount == 0)
        emulator.resize(columns: 10, rows: 4)
        ReflowCheck.expectRestored(emulator, original)
    }

    @Test func logicalLineSpanningScrollbackAndGridIsPulledBackOnWiden() {
        let text = String((0 ..< 50).map { Character(UnicodeScalar(UInt8(ascii: "a") + UInt8($0 % 26))) })
        var emulator = ReflowCheck.emulator(columns: 10, rows: 3, Input.text(text))
        #expect(emulator.screen.scrollbackCount == 2)
        #expect(emulator.screen.scrollbackLine(at: 1).isSoftWrapped)
        emulator.resize(columns: 25, rows: 3)
        ReflowCheck.golden(emulator, "reflow-pull-back-on-widen")
        #expect(emulator.screen.scrollbackCount == 0)
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 1, column: 24))
        #expect(emulator.screen.isWrapPending)
    }

    @Test func alternateScreenIsCroppedWhileTheNormalScreenIsReflowed() {
        let shell = Input.text("a long line of text that wraps") + Input.crlf + Input.text("$ ")
        var emulator = ReflowCheck.emulator(
            columns: 20,
            rows: 4,
            shell + Input.csi("?1049h") + Input.text("VIM 0123456789")
        )
        emulator.resize(columns: 10, rows: 4)
        ReflowCheck.golden(emulator, "reflow-alternate-cropped")
        emulator.feed(Input.csi("?1049l"))
        ReflowCheck.golden(emulator, "reflow-alternate-exit-shows-reflowed-shell")
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 3, column: 2))
        emulator.feed(Input.text("ls"))
        #expect(emulator.screen.characters(atRow: 3, column: 2) == ["l"])
    }

    @Test func columnsAndRowsChangedAtOnce() {
        var emulator = ReflowCheck.emulator(
            columns: 12,
            rows: 3,
            Input.text("first line here") + Input.crlf + Input.text("second")
        )
        emulator.resize(columns: 6, rows: 5)
        ReflowCheck.golden(emulator, "reflow-columns-and-rows")
        // `second` fills the 6 columns, so the cursor after it is a pending wrap on the last column.
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 3, column: 5))
        #expect(emulator.screen.isWrapPending)
    }

    @Test func rowsOnlyChangeKeepsSoftWrapsAndPaddingAsBefore() {
        var emulator = ReflowCheck.emulator(columns: 5, rows: 3, Input.text("abcd中ef") + Input.crlf + Input.text("x"))
        let rows = emulator.screen.grid
        emulator.resize(columns: 5, rows: 6)
        #expect(Array(emulator.screen.grid.prefix(3)) == Array(rows))
        #expect(emulator.screen.row(at: 0).hasWrapPadding)
        emulator.resize(columns: 5, rows: 2)
        #expect(emulator.screen.scrollbackCount == 1)
        #expect(emulator.screen.scrollbackLine(at: 0).endsWithWrapPadding)
        ReflowCheck.golden(emulator, "reflow-rows-only-unchanged")
    }

    @Test func editingTheLastColumnClearsThePadding() {
        var emulator = ReflowCheck.emulator(columns: 5, rows: 2, Input.text("abcd中"))
        #expect(emulator.screen.row(at: 0).hasWrapPadding)
        emulator.feed(Input.csi("1;5H") + Input.text("e"))
        #expect(!emulator.screen.row(at: 0).hasWrapPadding)
        #expect(emulator.screen.row(at: 0).isSoftWrapped)
        let deleted = ReflowCheck.emulator(
            columns: 5,
            rows: 2,
            Input.text("abcd中") + Input.csi("1;1H") + Input.csi("P")
        )
        #expect(!deleted.screen.row(at: 0).hasWrapPadding)
    }
}
