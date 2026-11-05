@testable import TerminalCore
import Testing

/// TE-SCR-10: narrowing and widening back restores the lines and keeps the cursor on its logical character
/// (brief T13 "Done when", golden fixtures `reflow-*`).
struct ReflowRoundTripTests {
    private typealias Input = ScreenInput

    /// A prompt line, two long soft-wrapped lines, a hard line wider than 40, blank lines and a prompt with the
    /// cursor after it, on a 120 × 10 screen.
    private static let shellSession: [UInt8] = {
        let long = (1 ... 30).map { "word\($0)" }.joined(separator: " ")
        let hard = String(repeating: "0123456789", count: 6)
        return Input.text("$ ls -la") + Input.crlf + Input.text(long + " " + long) + Input.crlf
            + Input.text(hard) + Input.crlf + Input.crlf + Input.crlf + Input.text(long) + Input.crlf
            + Input.text("$ ")
    }()

    @Test func narrowTo40AndBackTo120RestoresEverything() {
        let original = ReflowCheck.emulator(columns: 120, rows: 10, Self.shellSession)
        var emulator = original
        emulator.resize(columns: 40, rows: 10)
        ReflowCheck.golden(emulator, "reflow-120-to-40")
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 9, column: 2))
        #expect(ReflowCheck.characterAtCursor(emulator) == " ")
        emulator.resize(columns: 120, rows: 10)
        ReflowCheck.expectRestored(emulator, original)
    }

    @Test func pendingWrapAtTheLastColumnNarrowsAndWidens() {
        let original = ReflowCheck.emulator(columns: 10, rows: 2, Input.text("0123456789"))
        var emulator = original
        // 4 columns: `0123` / `4567` / `89`; the cursor stands after `9`, a real column now.
        emulator.resize(columns: 4, rows: 2)
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 1, column: 2))
        #expect(!emulator.screen.isWrapPending)
        // 5 columns: `01234` / `56789`, full, so the wrap is pending again.
        emulator.resize(columns: 5, rows: 2)
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 1, column: 4))
        #expect(emulator.screen.isWrapPending)
        emulator.resize(columns: 10, rows: 2)
        ReflowCheck.expectRestored(emulator, original)
        emulator.feed(Input.text("x"))
        ReflowCheck.golden(emulator, "reflow-pending-wrap-round-trip")
    }

    @Test func savedCursorRestoresToTheSameCharacter() {
        let text = "hello world foo bar"
        var emulator = ReflowCheck.emulator(
            columns: 20,
            rows: 6,
            Input.text(text) + Input.csi("1;13H") + Input.esc("7")
        )
        #expect(ReflowCheck.characterAtCursor(emulator) == "f")
        emulator.feed(Input.csi("3;1H"))
        emulator.resize(columns: 7, rows: 6)
        emulator.feed(Input.esc("8"))
        #expect(ReflowCheck.characterAtCursor(emulator) == "f")
        emulator.feed(Input.csi("3;1H"))
        emulator.resize(columns: 20, rows: 6)
        emulator.feed(Input.esc("8"))
        #expect(ReflowCheck.characterAtCursor(emulator) == "f")
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 0, column: 12))
    }

    @Test func wideCharacterAtTheNewEdgeLeavesPaddingAndRejoins() {
        // `abcd中efg` in 10 columns; at 5 columns 中's head would land in column 5, so it moves down.
        let original = ReflowCheck.emulator(columns: 10, rows: 3, Input.text("abcd中efg"))
        var emulator = original
        emulator.resize(columns: 5, rows: 3)
        ReflowCheck.golden(emulator, "reflow-wide-at-edge-padding")
        #expect(emulator.screen.row(at: 0).hasWrapPadding)
        emulator.resize(columns: 10, rows: 3)
        ReflowCheck.expectRestored(emulator, original)
    }

    @Test func printTimePaddingRejoinsWithoutAnExtraSpace() {
        var emulator = ReflowCheck.emulator(columns: 5, rows: 2, Input.text("abcd中ef"))
        #expect(emulator.screen.row(at: 0).hasWrapPadding)
        emulator.resize(columns: 10, rows: 2)
        ReflowCheck.golden(emulator, "reflow-print-padding-rejoins")
        let row = emulator.screen.row(at: 0)
        #expect(!row.isSoftWrapped && !row.hasWrapPadding)
        #expect(row.characters(at: 4) == ["中"])
    }

    @Test func combiningClusterAndZWJEmojiMoveWholeAcrossTheEdge() {
        let vietnamese = "e\u{302}\u{301}"
        let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"
        let original = ReflowCheck.emulator(
            columns: 12,
            rows: 3,
            Input.text("xyzab" + vietnamese + "c") + Input.crlf + Input.text("abcd" + family + "!")
        )
        var emulator = original
        emulator.resize(columns: 5, rows: 3)
        ReflowCheck.golden(emulator, "reflow-cluster-and-zwj-at-edge")
        emulator.resize(columns: 12, rows: 3)
        ReflowCheck.expectRestored(emulator, original)
    }
}
