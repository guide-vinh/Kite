@testable import TerminalCore
import Testing

/// Round B1 of brief T17: a scroll up reuses the rows that leave the region (`TerminalRow.reset(blank:)`) instead of
/// allocating blank rows. The rows that appear must equal fresh blank rows of the erase blank, and nothing of the old
/// content (clusters, wrap marks, links) may survive.
struct RowRecyclingTests {
    @Test(arguments: [TerminalCell.blank, TerminalCell.blank(styleID: 3)])
    func resetRowEqualsAFreshRow(blank: TerminalCell) {
        var emulator = TerminalEmulator(columns: 6, rows: 2)
        emulator.feed(ScreenInput.text("e\u{301}中ab👍\u{200D}x") + ScreenInput.text("wrapped"))
        var row = emulator.screen.row(at: 0)
        #expect(row.isSoftWrapped && !row.clusters.isEmpty)
        row.reset(blank: blank)
        let fresh = TerminalRow(columns: 6, blank: blank)
        #expect(row == fresh)
        #expect(Array(row.cells) == Array(fresh.cells) && row.clusters.isEmpty && !row.hasWrapPadding)
    }

    @Test func scrolledInRowsAreBlankWithTheEraseBackground() {
        var emulator = TerminalEmulator(columns: 4, rows: 3)
        emulator.feed(ScreenInput.text("ab\u{301}c中") + ScreenInput.csi("41m") + ScreenInput.crlf + ScreenInput.crlf)
        emulator.feed(ScreenInput.crlf + ScreenInput.csi("2S"))
        var styles = emulator.screen.styles
        let erase = styles.id(for: TerminalStyle(background: .indexed(1)))
        #expect(styles.count == emulator.screen.styles.count, "the erase style is already in the table")
        let blankRow = TerminalRow(columns: 4, blank: .blank(styleID: erase ?? TerminalCell.defaultStyleID))
        #expect(erase != nil)
        for index in 0 ..< 3 {
            #expect(emulator.screen.row(at: index) == blankRow, "row \(index)")
            #expect(emulator.screen.row(at: index).clusters.isEmpty)
        }
        #expect(emulator.scrollbackLine(at: 0).characters(at: 1) == ["b", "\u{301}"])
    }

    @Test func scrollInsideARegionRecyclesOnlyTheRegion() {
        var emulator = TerminalEmulator(columns: 3, rows: 4)
        emulator.feed(ScreenInput.numberedRows(4) + ScreenInput.csi("2;3r") + ScreenInput.csi("3;1H"))
        emulator.feed(ScreenInput.lf + ScreenInput.text("x"))
        let rows = (0 ..< 4).map { emulator.screen.row(at: $0).cells.map { $0.scalar ?? " " } }
        #expect(rows == [["1", " ", " "], ["3", " ", " "], ["x", " ", " "], ["4", " ", " "]])
        #expect(emulator.scrollbackCount == 0)
    }
}
