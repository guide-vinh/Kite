@testable import TerminalCore
import Testing

/// `TerminalStyleTable` and the screen's interning (brief T6 item 4): stable ids, compaction that keeps what is
/// visible, and the fall-back to the default id when the table stays full.
struct StyleTableTests {
    private typealias Input = ScreenInput

    private static func red(_ level: UInt8) -> TerminalStyle {
        TerminalStyle(foreground: .rgb(red: level, green: 0, blue: 0))
    }

    @Test func sameStyleGetsTheSameID() {
        var table = TerminalStyleTable()
        #expect(table.id(for: .default) == 0)
        let bold = TerminalStyle(attributes: .bold)
        let first = table.id(for: bold)
        #expect(first == 1)
        #expect(table.id(for: Self.red(1)) == 2)
        #expect(table.id(for: bold) == first)
        #expect(table.style(for: 2) == Self.red(1))
        #expect(table.style(for: 99) == .default)
        #expect(table.count == 3)
    }

    @Test func fullTableRefusesNewStylesAndCompactKeepsUsedOnes() {
        var table = TerminalStyleTable(maxCount: 3)
        #expect(table.id(for: Self.red(1)) == 1)
        #expect(table.id(for: Self.red(2)) == 2)
        #expect(table.id(for: Self.red(3)) == nil)
        let remap = table.compact(keeping: [false, false, true])
        #expect(remap == [0, 0, 1])
        #expect(table.style(for: 1) == Self.red(2))
        #expect(table.id(for: Self.red(3)) == 2)
    }

    @Test func emulatorDefaultCapIsTheLimit() {
        let emulator = TerminalEmulator(columns: 4, rows: 1)
        #expect(emulator.screen.styles.maxCount == TerminalLimits.maxStyles)
    }

    /// Ten colours with a cap of 4 (default + 3): each new colour compacts away the ones no cell uses any more,
    /// and the screen looks the same before and after every compaction. Between two colours, `a` is rewritten
    /// often enough (one compaction budget of cell writes) for the next compaction to be due.
    @Test func compactionKeepsVisibleStyles() {
        var emulator = TerminalEmulator(
            columns: 12, rows: 2, scrollbackLineCap: 10, maxScrollbackBytes: 1 << 20, maxStyles: 4
        )
        let budget = TerminalScreen.styleCompactionScreensPerRun * 12 * 2
        emulator.feed(Input.csi("38;5;1m") + Input.text("a") + Input.csi("38;5;2m") + Input.text("b"))
        for color in 3 ... 12 {
            let before = TerminalScreenSnapshot.text(of: emulator.screen)
            emulator.feed(Input.csi("38;5;\(color)m"))
            #expect(Array(TerminalScreenSnapshot.text(of: emulator.screen).utf8) == Array(before.utf8))
            emulator.feed(repeatElement(Input.csi("1;1H") + Input.text("a"), count: budget).joined())
            #expect(emulator.screen.styles.count <= 4)
            #expect(emulator.style(atRow: 0, column: 1).foreground == .indexed(2))
            #expect(emulator.style(atRow: 0, column: 0).foreground == .indexed(UInt8(color)))
        }
        #expect(emulator.screen.droppedStyleCount == 0)
    }

    @Test func compactionAloneDoesNotChangeTheSnapshot() {
        var emulator = TerminalEmulator(
            columns: 8,
            rows: 2,
            scrollbackLineCap: 10,
            maxScrollbackBytes: 1 << 20,
            maxStyles: 5
        )
        emulator.feed(Input.csi("31m") + Input.text("a") + Input.csi("32m") + Input.text("b") + Input.csi("33m"))
        emulator.feed(Input.text("c") + Input.csi("1;2H") + Input.csi("0m") + Input.text("x") + Input.esc("7"))
        emulator.feed(Input.csi("2;1H") + Input.csi("44m") + Input.text("y"))
        let before = TerminalScreenSnapshot.text(of: emulator.screen, includeScrollback: true)
        #expect(emulator.screen.styles.count == 5)
        emulator.feed(Input.csi("45m"))
        #expect(emulator.screen.styles.count == 5)
        #expect(Array(TerminalScreenSnapshot.text(of: emulator.screen, includeScrollback: true).utf8) ==
            Array(before.utf8))
        #expect(emulator.screen.currentStyle == TerminalStyle(background: .indexed(5)))
        // DECRC restores the saved default style and position (row 1, column 3): `z` replaces `c`.
        emulator.feed(Input.esc("8") + Input.text("z"))
        #expect(emulator.style(atRow: 0, column: 2) == .default)
        #expect(emulator.style(atRow: 0, column: 0).foreground == .indexed(1))
    }

    /// Compaction frees id 1, so the saved cursor's style moves from id 2 to id 1; DECRC must still restore it.
    @Test func compactionRemapsTheSavedCursorStyle() {
        var emulator = TerminalEmulator(
            columns: 8, rows: 2, scrollbackLineCap: 10, maxScrollbackBytes: 1 << 20, maxStyles: 4
        )
        emulator.feed(Input.csi("31m") + Input.text("a") + Input.csi("32m") + Input.esc("7"))
        emulator.feed(Input.csi("?1049h") + Input.esc("7") + Input.csi("?1049l"))
        emulator.feed(Input.cr + Input.csi("33m") + Input.text("b") + Input.csi("34m"))
        #expect(emulator.screen.styles.count == 4)
        emulator.feed(Input.esc("8") + Input.text("c"))
        #expect(emulator.style(atRow: 0, column: 1).foreground == .indexed(2))
        emulator.feed(Input.csi("?47h") + Input.esc("8") + Input.text("d"))
        #expect(emulator.style(atRow: 0, column: 1).foreground == .indexed(2))
    }

    /// The current style is on no cell when an erase needs a new style: compaction keeps it, the erase style does
    /// not fit and falls back to the default.
    @Test func compactionKeepsTheCurrentStyle() {
        var emulator = TerminalEmulator(
            columns: 8, rows: 1, scrollbackLineCap: 10, maxScrollbackBytes: 1 << 20, maxStyles: 3
        )
        emulator.feed(Input.csi("31m") + Input.text("a") + Input.csi("32;41m") + Input.csi("K") + Input.text("b"))
        #expect(emulator.style(atRow: 0, column: 1) == TerminalStyle(foreground: .indexed(2), background: .indexed(1)))
        #expect(emulator.style(atRow: 0, column: 2) == .default)
        #expect(emulator.screen.droppedStyleCount == 1)
    }

    @Test func overflowFallsBackToTheDefaultIDAndCounts() {
        var emulator = TerminalEmulator(
            columns: 4,
            rows: 1,
            scrollbackLineCap: 10,
            maxScrollbackBytes: 1 << 20,
            maxStyles: 3
        )
        emulator.feed(Input.csi("31m") + Input.text("a") + Input.csi("32m") + Input.text("b"))
        emulator.feed(Input.csi("33m") + Input.text("c"))
        #expect(emulator.screen.droppedStyleCount == 1)
        #expect(emulator.style(atRow: 0, column: 2) == .default)
        #expect(emulator.style(atRow: 0, column: 0).foreground == .indexed(1))
        #expect(emulator.style(atRow: 0, column: 1).foreground == .indexed(2))
    }
}
