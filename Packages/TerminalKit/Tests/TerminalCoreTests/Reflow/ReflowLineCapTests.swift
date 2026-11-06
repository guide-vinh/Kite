@testable import TerminalCore
import Testing

/// Brief T18 fix round 1, item 3 (SEC-02): a width change rejoins at most `lineCellCap` cells of one logical line;
/// a longer run is reflowed in parts, each within the cap, and keeps every character. Counted cells, not memory.
struct ReflowLineCapTests {
    private static let columns = 40
    private static let newColumns = 33
    private static let rows = 5
    private static let characters = 50000
    private static let smallCap = 4000
    /// `MemoryLayout<ReflowCell>.stride` on arm64 (report T18 fix round 1).
    private static let reflowCellStride = 40

    /// One logical line of `characters` letters filling the scrollback (no line break anywhere).
    private static func emulator(columns: Int = columns, characters: Int = characters) -> TerminalEmulator {
        var emulator = TerminalEmulator(
            columns: columns, rows: rows, scrollbackLineCap: TerminalDefaults.maxScrollbackLines,
            maxScrollbackBytes: TerminalLimits.maxScrollbackBytes, maxStyles: TerminalLimits.maxStyles
        )
        emulator.feed([UInt8](repeating: UInt8(ascii: "a"), count: characters))
        return emulator
    }

    /// Reflows `emulator`'s normal screen to `columns` with `cap`; returns the reflow (for its counts) and result.
    private static func reflow(
        _ emulator: TerminalEmulator, columns: Int, cap: Int
    ) -> (TerminalReflow, ReflowResult) {
        let screen = emulator.screen
        var reflow = TerminalReflow(
            columns: columns, rows: rows, scrollback: screen.scrollback, grid: screen.grid, styles: screen.styles,
            links: screen.hyperlinks, lineCellCap: cap
        )
        let anchor = ReflowTarget(position: screen.cursor, isWrapPending: screen.isWrapPending)
        let result = reflow.run(anchor: anchor, saved: nil)
        return (reflow, result)
    }

    /// The letters in the result: scrollback lines and grid rows hold only `a`s and trimmed blanks.
    private static func letterCount(_ result: ReflowResult) -> Int {
        result.scrollbackLines.reduce(0) { $0 + $1.columns }
            + result.gridRows.reduce(0) { $0 + $1.cells.count { !$0.isDefaultBlank } }
    }

    @Test func longLineIsRejoinedInPartsWithinTheCap() {
        let emulator = Self.emulator()
        let (reflow, result) = Self.reflow(emulator, columns: Self.newColumns, cap: Self.smallCap)
        #expect(reflow.largestLineCells <= Self.smallCap)
        #expect(reflow.largestLineCells > Self.smallCap - Self.columns, "parts are filled up to the cap")
        #expect(Self.letterCount(result) == Self.characters)
    }

    /// A line within the cap reflows exactly as with no cap at all.
    @Test func lineWithinTheCapIsUnchanged() {
        let emulator = Self.emulator(characters: Self.smallCap - Self.columns)
        let (capped, cappedResult) = Self.reflow(emulator, columns: Self.newColumns, cap: Self.smallCap)
        let (_, freeResult) = Self.reflow(emulator, columns: Self.newColumns, cap: Int.max)
        #expect(capped.largestLineCells == Self.smallCap - Self.columns)
        #expect(cappedResult.scrollbackLines == freeResult.scrollbackLines)
        #expect(cappedResult.gridRows.map(\.cells.count) == freeResult.gridRows.map(\.cells.count))
        #expect(cappedResult.anchor == freeResult.anchor)
    }

    /// The size the cap's memory estimate in `TerminalLimits.maxReflowLineCells` uses: measured, not assumed.
    @Test func reflowCellStride() {
        #expect(MemoryLayout<ReflowCell>.stride == Self.reflowCellStride)
    }

    /// The default cap (the one `TerminalScreen.reflow` uses): a run longer than `maxReflowLineCells` at the widest
    /// grid is rejoined in parts no larger than the cap, and keeps every character.
    @Test func defaultCapBoundsAWidthChange() {
        let characters = TerminalLimits.maxReflowLineCells + TerminalLimits.maxColumns * Self.rows
        let emulator = Self.emulator(columns: TerminalLimits.maxColumns, characters: characters)
        let screen = emulator.screen
        var reflow = TerminalReflow(
            columns: TerminalLimits.maxColumns - 1, rows: Self.rows, scrollback: screen.scrollback,
            grid: screen.grid, styles: screen.styles, links: screen.hyperlinks
        )
        let result = reflow.run(anchor: ReflowTarget(position: screen.cursor, isWrapPending: false), saved: nil)
        #expect(reflow.lineCellCap == TerminalLimits.maxReflowLineCells)
        #expect(reflow.largestLineCells <= TerminalLimits.maxReflowLineCells)
        #expect(Self.letterCount(result) == characters)
    }
}
