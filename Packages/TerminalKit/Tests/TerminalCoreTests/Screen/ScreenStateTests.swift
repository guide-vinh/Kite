@testable import TerminalCore
import Testing

/// Round B state the snapshot does not show: change tracking after switches, resets and region scrolls, the
/// unhandled counter for the new sequences, per-screen saved cursors and the DEC Special Graphics table.
struct ScreenStateTests {
    private typealias Input = ScreenInput

    @Test func screenSwitchNeedsAFullRedrawOnlyWhenTheScreenChanges() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        _ = emulator.takeChanges()
        emulator.feed(Input.csi("?1049h"))
        #expect(emulator.takeChanges().needsFullRedraw)
        emulator.feed(Input.csi("?1049h") + Input.csi("?47h") + Input.csi("?1047h"))
        #expect(!emulator.takeChanges().needsFullRedraw)
        emulator.feed(Input.csi("?47l"))
        #expect(emulator.takeChanges().needsFullRedraw)
        #expect(!emulator.screen.isAlternateScreenActive)
    }

    @Test func risNeedsAFullRedrawAndKeepsTheCounters() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        emulator.feed([0x07] + Input.csi("1$m") + Input.csi(">4;1m") + Input.text("abc") + Input.csi("?1049h"))
        _ = emulator.takeChanges()
        emulator.feed(Input.esc("c"))
        #expect(emulator.takeChanges().needsFullRedraw)
        #expect(emulator.screen.bellCount == 1)
        #expect(emulator.screen.unhandledSequenceCount == 1)
        #expect(emulator.screen.ignoredSequenceCount == 1)
        #expect(!emulator.screen.isAlternateScreenActive)
        #expect(emulator.screen.inactiveGrid.allSatisfy { $0 == TerminalRow(columns: 10) })
    }

    @Test func alternateScreenNeverReportsScrolledUp() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Input.csi("?1049h") + Input.csi("3;1H"))
        _ = emulator.takeChanges()
        emulator.feed(Input.lf + Input.esc("D") + Input.csi("S"))
        #expect(emulator.takeChanges() == TerminalScreenChanges(dirtyRows: [0, 1, 2]))
    }

    @Test func partialRegionScrollMarksTheRegionRows() {
        var emulator = TerminalEmulator(columns: 10, rows: 5)
        emulator.feed(Input.csi("2;3r") + Input.csi("3;1H"))
        _ = emulator.takeChanges()
        emulator.feed(Input.lf)
        #expect(emulator.takeChanges() == TerminalScreenChanges(dirtyRows: [1, 2]))
    }

    @Test func roundBSequencesAreHandled() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        emulator.feed(Input.esc("7") + Input.esc("8") + Input.esc("D") + Input.esc("E") + Input.esc("M"))
        emulator.feed(Input.esc("H") + Input.esc("(0") + Input.esc(")B") + Input.esc("#8") + Input.esc("c"))
        emulator.feed(Input.csi("2;3r") + Input.csi("r") + Input.csi("s") + Input.csi("u") + Input.csi("g"))
        emulator.feed(Input.csi("3g") + Input.csi("2I") + Input.csi("Z") + Input.csi("!p") + Input.csi("?6;6l"))
        emulator.feed(Input.csi("?47;1047;1048;1049h") + Input.csi("?1049;1048;1047;47l") + Input.csi("4;4r"))
        #expect(emulator.screen.unhandledSequenceCount == 0)
    }

    @Test func otherSequencesNearRoundBAreCounted() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        emulator.feed(Input.csi("1u") + Input.csi(">1u") + Input.csi("1s") + Input.csi("2g") + Input.csi("?r"))
        emulator.feed(Input.esc("(A") + Input.esc("#3") + Input.esc("*0") + Input.esc("(%5"))
        // `CSI > 1 u` is the kitty keyboard push: recognised and ignored until Q4 (brief T7).
        #expect(emulator.screen.unhandledSequenceCount == 8)
        #expect(emulator.screen.ignoredSequenceCount == 1)
    }

    @Test func eachScreenHasItsOwnSavedCursor() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        emulator.feed(Input.csi("2;2H") + Input.esc("7") + Input.csi("?47h") + Input.csi("3;3H") + Input.esc("7"))
        #expect(emulator.screen.savedCursor?.position == TerminalCursorPosition(row: 2, column: 2))
        #expect(emulator.screen.inactiveSavedCursor?.position == TerminalCursorPosition(row: 1, column: 1))
        emulator.feed(Input.csi("?47l") + Input.esc("8"))
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 1, column: 1))
    }

    @Test func decstrResetsTheCurrentSavedCursorOnly() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        emulator.feed(Input.csi("2;2H") + Input.esc("7") + Input.csi("?47h") + Input.esc("7") + Input.csi("!p"))
        #expect(emulator.screen.savedCursor == nil)
        #expect(emulator.screen.inactiveSavedCursor?.position == TerminalCursorPosition(row: 1, column: 1))
    }

    @Test func specialGraphicsTableCoversTheRangeWithNarrowGlyphs() {
        #expect(DECSpecialGraphics.count == Int(DECSpecialGraphics.last - DECSpecialGraphics.first) + 1)
        for value in DECSpecialGraphics.first ... DECSpecialGraphics.last {
            guard let scalar = Unicode.Scalar(value) else {
                Issue.record("no scalar \(value)")
                continue
            }
            let glyph = DECSpecialGraphics.map(scalar)
            #expect(glyph != scalar, "0x\(String(value, radix: 16)) is not replaced")
            #expect(UnicodeWidth.width(of: glyph) == 1, "0x\(String(value, radix: 16)) is not one column wide")
        }
        #expect(DECSpecialGraphics.map("A") == "A")
        #expect(DECSpecialGraphics.map("^") == "^")
    }
}
