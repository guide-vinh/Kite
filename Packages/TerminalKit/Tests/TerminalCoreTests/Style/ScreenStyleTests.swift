@testable import TerminalCore
import Testing

/// Cell styles on the screen (brief T6 items 5–6): DECSC/DECRC, RIS and DECSTR, the public style access, and the
/// unhandled counter for SGR-like sequences that are not SGR.
struct ScreenStyleTests {
    private typealias Input = ScreenInput

    @Test func decscDecrcRestoresTheStyle() {
        var emulator = TerminalEmulator(columns: 6, rows: 2)
        emulator.feed(Input.csi("1;38;5;196m") + Input.esc("7") + Input.csi("0;3m") + Input.text("a"))
        emulator.feed(Input.esc("8") + Input.text("b"))
        #expect(emulator.style(atRow: 0, column: 0) == TerminalStyle(foreground: .indexed(196), attributes: .bold))
        #expect(emulator.screen.currentStyle == TerminalStyle(foreground: .indexed(196), attributes: .bold))
        emulator.feed(Input.csi("?1049h") + Input.csi("4m") + Input.csi("?1049l") + Input.text("c"))
        #expect(emulator.style(atRow: 0, column: 1).attributes == .bold)
    }

    @Test func risResetsTheStyle() {
        var emulator = TerminalEmulator(columns: 6, rows: 2)
        emulator.feed(Input.csi("1;41m") + Input.text("a") + Input.esc("c") + Input.text("b"))
        #expect(emulator.style(atRow: 0, column: 0) == .default)
        #expect(emulator.screen.currentStyle == .default)
        #expect(emulator.screen.styles.count == 1)
    }

    @Test func decstrResetsTheStyleAndKeepsTheCells() {
        var emulator = TerminalEmulator(columns: 6, rows: 2)
        emulator.feed(Input.csi("7m") + Input.text("a") + Input.csi("!p") + Input.text("b"))
        #expect(emulator.style(atRow: 0, column: 0).attributes == .inverse)
        #expect(emulator.style(atRow: 0, column: 1) == .default)
    }

    @Test func styleOfACellMatchesStyleAtItsPosition() {
        var emulator = TerminalEmulator(columns: 6, rows: 2)
        emulator.feed(Input.csi("4:3;58:2::9:8:7m") + Input.text("中"))
        let row = emulator.screen.row(at: 0)
        let expected = TerminalStyle(underlineColor: .rgb(red: 9, green: 8, blue: 7), underline: .curly)
        #expect(emulator.style(of: row.cells[0]) == expected)
        #expect(emulator.style(of: row.cells[1]) == expected)
        #expect(emulator.screen.style(atRow: 0, column: 2) == .default)
    }

    @Test func sgrIsHandledAndLookalikesAreCounted() {
        var emulator = TerminalEmulator(columns: 6, rows: 2)
        emulator.feed(Input.csi("m") + Input.csi("1;;3m") + Input.csi("38;5m") + Input.csi("99m") + Input.csi("4:7m"))
        #expect(emulator.screen.unhandledSequenceCount == 0)
        emulator.feed(Input.csi(">4;2m") + Input.csi("?1m") + Input.csi("1$m"))
        // `CSI > 4;2 m` (XTMODKEYS) and `CSI ? 1 m` (XTQMODKEYS) are recognised and ignored (brief T7).
        #expect(emulator.screen.unhandledSequenceCount == 1)
        #expect(emulator.screen.ignoredSequenceCount == 2)
        // Only `1;;3m` left a mark: bold, then reset by the empty parameter, then italic.
        #expect(emulator.screen.currentStyle == TerminalStyle(attributes: .italic))
    }

    @Test func sgrDoesNotMoveTheCursorOrMarkRowsDirty() {
        var emulator = TerminalEmulator(columns: 6, rows: 2)
        emulator.feed(Input.text("ab"))
        _ = emulator.takeChanges()
        emulator.feed(Input.csi("1;31;48;2;1;2;3m"))
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 0, column: 2))
        #expect(emulator.takeChanges() == TerminalScreenChanges())
    }
}
