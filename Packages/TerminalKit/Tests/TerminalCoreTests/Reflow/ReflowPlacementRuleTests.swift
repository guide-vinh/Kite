@testable import TerminalCore
import Testing

/// The grid placement rule of fix round 2 (brief T13): a full screen stays bottom-anchored (widening pulls rows back
/// from the scrollback), a screen that was not full keeps its top row and scrolls only as far as the content needs.
struct ReflowPlacementRuleTests {
    private typealias Input = ScreenInput

    /// A prompt line, a long soft-wrapped command output and a prompt with the cursor after it.
    private static let session: [UInt8] = {
        let long = (1 ... 30).map { "word\($0)" }.joined(separator: " ")
        return Input.text("$ ls") + Input.crlf + Input.text(long + " " + long) + Input.crlf + Input.text(long)
            + Input.crlf + Input.text("$ ")
    }()

    /// Fix round 2 test a: the prompt on the bottom row with enough scrollback, both orders.
    @Test(arguments: [(120, 40), (40, 120)])
    func fullScreenRoundTripRestoresEverything(width: Int, other: Int) {
        let original = ReflowCheck.emulator(columns: width, rows: 6, Self.session)
        #expect(original.screen.cursor.row == 5)
        #expect(original.screen.scrollbackCount > 0)
        var emulator = original
        emulator.resize(columns: other, rows: 6)
        #expect(emulator.screen.cursor.row == 5)
        emulator.resize(columns: width, rows: 6)
        ReflowCheck.expectRestored(emulator, original)
    }

    /// Fix round 2 test b: a short scrollback, widen first. Widening pulls every scrollback row back and pads the
    /// bottom; narrowing back scrolls the same rows out again.
    @Test func fullScreenWithShortScrollbackWidensAndNarrowsBack() {
        let letters = String((0 ..< 180).map { Character(UnicodeScalar(UInt8(ascii: "a") + UInt8($0 % 26))) })
        let original = ReflowCheck.emulator(columns: 16, rows: 11, Input.text(letters) + Input.crlf + Input.text("$ "))
        #expect(original.screen.scrollbackCount == 2)
        #expect(original.screen.cursor == TerminalCursorPosition(row: 10, column: 2))
        var emulator = original
        emulator.resize(columns: 88, rows: 11)
        #expect(emulator.screen.scrollbackCount == 0)
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 3, column: 2))
        emulator.resize(columns: 16, rows: 11)
        ReflowCheck.expectRestored(emulator, original)
    }

    /// Fix round 2 test c: after `CSI H CSI 2J` (zsh Ctrl-L) the prompt stays on row 0 and no history comes back.
    @Test func promptAfterClearKeepsRowZero() {
        var bytes: [UInt8] = []
        for index in 1 ... 8 {
            bytes += Input.text("history \(index)") + Input.crlf
        }
        bytes += Input.csi("H") + Input.csi("2J") + Input.text("$ echo hello world")
        let original = ReflowCheck.emulator(columns: 20, rows: 5, bytes)
        let history = original.screen.scrollbackCount
        #expect(history > 0)
        var emulator = original
        emulator.resize(columns: 10, rows: 5)
        #expect(Self.text(of: emulator, row: 0) == "$ echo hel")
        #expect(Self.text(of: emulator, row: 1) == "lo world")
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 1, column: 8))
        #expect(emulator.screen.scrollbackCount == history)
        emulator.resize(columns: 40, rows: 5)
        #expect(Self.text(of: emulator, row: 0) == "$ echo hello world")
        #expect(emulator.screen.scrollbackCount == history)
        emulator.resize(columns: 20, rows: 5)
        ReflowCheck.expectRestored(emulator, original)
    }

    /// Fix round 2 test d: the cursor mid-screen with blank rows below. Narrowing keeps the top row and moves the
    /// cursor down; nothing goes to the scrollback while it fits, and scrolling starts only when it no longer fits.
    @Test func notFullScreenKeepsItsTopRowWhileTheContentFits() {
        let bytes = Input.text("first line") + Input.crlf + Input.text("second line is longer") + Input.crlf
            + Input.text("$ ")
        var emulator = ReflowCheck.emulator(columns: 30, rows: 6, bytes)
        #expect(emulator.screen.cursor.row == 2)
        emulator.resize(columns: 10, rows: 6)
        #expect(emulator.screen.scrollbackCount == 0)
        #expect(Self.text(of: emulator, row: 0) == "first line")
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 4, column: 2))
        // At 5 columns the content needs 8 rows: the grid scrolls so the cursor is on the last row.
        emulator.resize(columns: 5, rows: 6)
        #expect(emulator.screen.scrollbackCount == 2)
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 5, column: 2))
    }

    /// Fix round 2 test f: while the alternate screen is shown, the normal grid is placed by the same rule using the
    /// normal screen's saved cursor.
    @Test func alternateScreenPlacesTheNormalGridByItsSavedCursor() {
        var bytes: [UInt8] = []
        for index in 1 ... 8 {
            bytes += Input.text("history \(index)") + Input.crlf
        }
        let cleared = bytes + Input.csi("H") + Input.csi("2J") + Input.text("$ echo hello world")
        var notFull = ReflowCheck.emulator(columns: 20, rows: 5, cleared + Input.csi("?1049h") + Input.text("VIM"))
        let history = notFull.screen.scrollbackCount
        notFull.resize(columns: 10, rows: 5)
        notFull.feed(Input.csi("?1049l"))
        #expect(Self.text(of: notFull, row: 0) == "$ echo hel")
        #expect(notFull.screen.cursor == TerminalCursorPosition(row: 1, column: 8))
        #expect(notFull.screen.scrollbackCount == history)
        let shell = Input.text(String(repeating: "abcdefghij", count: 6)) + Input.crlf + Input.text("$ ")
        var full = ReflowCheck.emulator(columns: 10, rows: 3, shell + Input.csi("?1049h") + Input.text("VIM"))
        #expect(full.screen.scrollbackCount == 4)
        full.resize(columns: 30, rows: 3)
        full.feed(Input.csi("?1049l"))
        #expect(full.screen.scrollbackCount == 0)
        #expect(full.screen.cursor == TerminalCursorPosition(row: 2, column: 2))
    }

    /// Fix round 2 item 4: content more than `rows - 1` rows below the anchor is dropped (round-1 behaviour).
    @Test func contentFarBelowTheAnchorIsDropped() {
        let bytes = Input.text("aaaaaaaaaa") + Input.crlf + Input.text("b") + Input.crlf + Input.text("c")
            + Input.crlf + Input.text("d") + Input.csi("H")
        var emulator = ReflowCheck.emulator(columns: 10, rows: 4, bytes)
        emulator.resize(columns: 5, rows: 4)
        #expect(emulator.screen.scrollbackCount == 0)
        #expect((0 ..< 4).map { Self.text(of: emulator, row: $0) } == ["aaaaa", "aaaaa", "b", "c"])
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 0, column: 0))
    }

    /// The characters of grid row `row`, trailing spaces trimmed.
    private static func text(of emulator: TerminalEmulator, row: Int) -> String {
        var text = ""
        for column in 0 ..< emulator.screen.columns
            where emulator.screen.row(at: row).cells[column].width != .wideTail
        {
            text.unicodeScalars.append(contentsOf: emulator.screen.characters(atRow: row, column: column))
        }
        while text.last == " " {
            text.removeLast()
        }
        return text
    }
}
