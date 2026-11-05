@testable import TerminalCore
import Testing

/// Amortised style compaction (brief T6 fix round 2, TE-SEC-06): after the first compaction, the next one runs only
/// after `styleCompactionScreensPerRun × columns × rows` cell writes; until then a new style that does not fit falls
/// back to the default id and is counted.
struct StyleCompactionBudgetTests {
    private typealias Input = ScreenInput

    private static let columns = 4
    private static let rows = 1
    /// The default style plus one live style per cell: the table is full of live styles.
    private static let maxStyles = 5
    private static let newStyles = 1000

    private static var budget: Int {
        TerminalScreen.styleCompactionScreensPerRun * columns * rows
    }

    /// A 4 × 1 screen whose cells hold four distinct live colours; the table is full.
    private static func fullScreen() -> TerminalEmulator {
        var emulator = TerminalEmulator(
            columns: columns, rows: rows, scrollbackLineCap: 10, maxScrollbackBytes: 1 << 20, maxStyles: maxStyles
        )
        emulator.feed(Input.csi("31m") + Input.text("a") + Input.csi("32m") + Input.text("b"))
        emulator.feed(Input.csi("33m") + Input.text("c") + Input.csi("34m") + Input.text("d"))
        return emulator
    }

    private static func snapshot(_ emulator: TerminalEmulator) -> [UInt8] {
        Array(TerminalScreenSnapshot.text(of: emulator.screen, includeScrollback: true).utf8)
    }

    /// `count` new truecolor styles with no cell write in between.
    private static func newStyleSequences(_ count: Int) -> [UInt8] {
        Array((0 ..< count).map { Input.csi("38;2;\($0 % 256);\($0 / 256);7m") }.joined())
    }

    /// Rewrites columns 1–2 with the default style: two cell writes per repetition.
    private static func overwriteFirstTwoCells(_ repetitions: Int) -> [UInt8] {
        Array(repeatElement(Input.csi("1;1H") + Input.text("xy"), count: repetitions).joined())
    }

    @Test func manyNewStylesWithoutWritesCompactOnce() {
        var emulator = Self.fullScreen()
        #expect(emulator.screen.styles.count == Self.maxStyles)
        #expect(emulator.screen.styleCompactionCount == 0)
        let before = Self.snapshot(emulator)
        emulator.feed(Self.newStyleSequences(Self.newStyles))
        // The first compaction runs at once (fewer writes than the budget so far) and frees nothing.
        #expect(emulator.screen.styleCompactionCount == 1)
        #expect(emulator.screen.droppedStyleCount == Self.newStyles)
        #expect(emulator.screen.styles.count == Self.maxStyles)
        #expect(Self.snapshot(emulator) == before)
    }

    @Test func compactionRunsAgainAfterABudgetOfWrites() {
        var emulator = Self.fullScreen()
        emulator.feed(Self.newStyleSequences(Self.newStyles))
        let writesPerRepetition = 2
        let short = Self.budget / writesPerRepetition - 1
        // One repetition short of the budget: still not due.
        emulator.feed(Self.overwriteFirstTwoCells(short) + Input.csi("36m"))
        #expect(emulator.screen.styleCompactionCount == 1)
        #expect(emulator.screen.droppedStyleCount == Self.newStyles + 1)
        // The last repetition reaches the budget: the next new style compacts away the two dead colours.
        emulator.feed(Self.overwriteFirstTwoCells(1))
        let before = Self.snapshot(emulator)
        emulator.feed(Input.csi("35m"))
        #expect(emulator.screen.styleCompactionCount == 2)
        #expect(emulator.screen.droppedStyleCount == Self.newStyles + 1)
        #expect(emulator.screen.styles.count == Self.maxStyles - 1)
        #expect(emulator.screen.currentStyle == TerminalStyle(foreground: .indexed(5)))
        #expect(Self.snapshot(emulator) == before)
        #expect(emulator.style(atRow: 0, column: 0) == .default)
        #expect(emulator.style(atRow: 0, column: 2).foreground == .indexed(3))
        #expect(emulator.style(atRow: 0, column: 3).foreground == .indexed(4))
    }

    /// Erases count as writes too: two EL 2 on a 4-column row are one budget.
    @Test func erasesCountAsCellWrites() {
        var emulator = Self.fullScreen()
        emulator.feed(Self.newStyleSequences(1))
        #expect(emulator.screen.styleCompactionCount == 1)
        emulator.feed(Input.csi("0m") + Input.csi("2K"))
        #expect(emulator.screen.cellWritesSinceStyleCompaction == Self.columns)
        emulator.feed(Input.csi("2K") + Input.csi("35m"))
        #expect(emulator.screen.styleCompactionCount == 2)
        #expect(emulator.screen.styles.count == 2)
        #expect(emulator.screen.droppedStyleCount == 1)
    }
}
