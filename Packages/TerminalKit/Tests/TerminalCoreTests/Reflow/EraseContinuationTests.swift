@testable import TerminalCore
import Testing

/// Brief T13 fix round 3: an erase that leaves a whole row blank ends the continuation of the row above (its
/// soft-wrap and wrap-padding marks); above row 0 of the normal screen that is the newest scrollback line. Partial
/// erases keep the marks, and the alternate screen never touches the scrollback. Brief G1-B2: of the line erases only
/// EL 2 ends it.
struct EraseContinuationTests {
    private typealias Input = ScreenInput

    /// Two history lines, then a 35-column line on a 10 × 3 screen: its first row is the newest scrollback line and
    /// it continues into grid row 0.
    private static let history: [UInt8] = Input.text("h1") + Input.crlf + Input.text("h2") + Input.crlf
        + Input.text(String(repeating: "0123456789", count: 3) + "abcde")

    /// `CSI H CSI 2J` (zsh Ctrl-L).
    private static let clear: [UInt8] = Input.csi("H") + Input.csi("2J")

    /// Test a: after Ctrl-L the prompt is a line of its own; narrowing and widening never join history to it or
    /// bring history onto the screen.
    @Test func clearScreenEndsTheScrollbackLineContinuingIntoRowZero() {
        let original = ReflowCheck.emulator(columns: 10, rows: 3, Self.history + Self.clear + Input.text("$ ls"))
        #expect(original.screen.scrollbackCount == 3)
        #expect(!original.screen.scrollbackLine(at: 2).isSoftWrapped)
        var emulator = original
        emulator.resize(columns: 5, rows: 3)
        ReflowCheck.golden(emulator, "erase-clear-then-narrow")
        #expect(Self.gridText(of: emulator) == ["$ ls", "", ""])
        emulator.resize(columns: 20, rows: 3)
        ReflowCheck.golden(emulator, "erase-clear-then-widen")
        #expect(Self.gridText(of: emulator) == ["$ ls", "", ""])
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 0, column: 4))
        emulator.resize(columns: 10, rows: 3)
        ReflowCheck.expectRestored(emulator, original)
    }

    /// Test b: EL 2 on the continuation row inside the grid clears the soft-wrap and padding marks of the row above.
    @Test(arguments: ["abcdefg", "abcd中"])
    func eraseLineOnTheContinuationRowEndsTheRowAbove(text: String) {
        var emulator = ReflowCheck.emulator(columns: 5, rows: 3, Input.text(text))
        #expect(emulator.screen.row(at: 0).isSoftWrapped)
        emulator.feed(Input.csi("2;3H") + Input.csi("2K"))
        #expect(!emulator.screen.row(at: 0).isSoftWrapped)
        #expect(!emulator.screen.row(at: 0).hasWrapPadding)
        if text == "abcdefg" {
            ReflowCheck.golden(emulator, "erase-el-2-ends-row-above")
        }
    }

    /// ED 0 from column 0 and ED 1 through the last column erase whole rows, so the row above stops continuing.
    @Test func wholeRowDisplayErasesEndTheRowAbove() {
        let erased = Input.text("abcdefg") + Input.csi("2;1H") + Input.csi("J")
        let below = ReflowCheck.emulator(columns: 5, rows: 3, erased)
        #expect(!below.screen.row(at: 0).isSoftWrapped)
        var above = ReflowCheck.emulator(columns: 10, rows: 3, Self.history)
        #expect(above.screen.scrollbackLine(at: 2).isSoftWrapped)
        above.feed(Input.csi("1;10H") + Input.csi("1J"))
        #expect(!above.screen.scrollbackLine(at: 2).isSoftWrapped)
        #expect(above.screen.scrollbackCount == 3)
    }

    /// EL 0 from column 0 and EL 1 through the last column cover the whole row but keep the marks above (brief G1-B2,
    /// replacing round 3's reading of them as ED 0/1): zsh erases a row the terminal wrapped its typed line into with
    /// CR EL 0, then redraws it, and the line must stay one logical line. Only EL 2 ends the continuation.
    @Test(arguments: [("2;1H", "K"), ("2;5H", "1K")])
    func wholeRowLineErasesBesidesEL2KeepTheRowAbove(position: String, sequence: String) {
        var emulator = ReflowCheck.emulator(columns: 5, rows: 3, Input.text("abcd中x"))
        emulator.feed(Input.csi(position) + Input.csi(sequence))
        #expect(emulator.screen.row(at: 0).isSoftWrapped)
        #expect(emulator.screen.row(at: 0).hasWrapPadding)
    }

    /// Partial erases (EL 0/1, ECH, DCH not covering the whole row; ED 1 not reaching the last column of row 0) keep
    /// the marks above.
    @Test(arguments: ["K", "1K", "2X", "P"])
    func partialEraseKeepsTheRowAbove(sequence: String) {
        var emulator = ReflowCheck.emulator(columns: 5, rows: 3, Input.text("abcd中x") + Input.csi("2;3H"))
        emulator.feed(Input.csi(sequence))
        #expect(emulator.screen.row(at: 0).isSoftWrapped)
        #expect(emulator.screen.row(at: 0).hasWrapPadding)
        var history = ReflowCheck.emulator(columns: 10, rows: 3, Self.history + Input.csi("1;9H") + Input.csi("1J"))
        #expect(history.screen.scrollbackLine(at: 2).isSoftWrapped)
        history.feed(Input.csi("1;3H") + Input.csi(sequence))
        #expect(history.screen.scrollbackLine(at: 2).isSoftWrapped)
    }

    /// Test c: the same erases on the alternate screen leave the scrollback as it was.
    @Test func alternateScreenEraseLeavesTheScrollback() {
        let alternate = Input.csi("?1049h") + Input.text("VIM") + Self.clear + Input.csi("2K") + Input.csi("1J")
        var emulator = ReflowCheck.emulator(columns: 10, rows: 3, Self.history + alternate)
        #expect(emulator.screen.scrollbackCount == 3)
        #expect(emulator.screen.scrollbackLine(at: 2).isSoftWrapped)
        ReflowCheck.golden(emulator, "erase-alternate-keeps-scrollback")
        emulator.feed(Input.csi("?1049l"))
        #expect(emulator.screen.scrollbackLine(at: 2).isSoftWrapped)
        #expect(Self.gridText(of: emulator).first == "0123456789")
    }

    /// The characters of each grid row, trailing spaces trimmed.
    private static func gridText(of emulator: TerminalEmulator) -> [String] {
        (0 ..< emulator.screen.rows).map { row in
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
}
