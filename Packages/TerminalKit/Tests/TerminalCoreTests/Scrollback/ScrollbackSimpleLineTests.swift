@testable import TerminalCore
import Testing

/// Round B1 of brief T17: a scrollback line whose stored cells are all narrow with one scalar ("simple") keeps only
/// its scalar array; every other line keeps the per-cell starts and widths. Both forms must read back the row's
/// characters, widths and styles, every simple line must be stored in the simple form (also when built from reflow
/// parts), and the byte estimate counts only the arrays held.
struct ScrollbackSimpleLineTests {
    private static let columns = 8

    @Test func simpleRowIsStoredAsScalarsOnly() {
        var styles = TerminalStyleTable()
        let red = styles.id(for: TerminalStyle(foreground: .indexed(1))) ?? TerminalCell.defaultStyleID
        var row = TerminalRow(columns: Self.columns)
        for (column, scalar) in "ab cd".unicodeScalars.enumerated() {
            row.writeNarrow(scalar, at: column, styleID: column == 1 ? red : TerminalCell.defaultStyleID)
        }
        let line = TerminalScrollbackLine(row: row, styles: styles)
        #expect(line.widths.isEmpty && line.scalarStarts.isEmpty)
        #expect(line.scalars == ContiguousArray("ab cd".unicodeScalars))
        Self.expectReadsBack(line, row: row, styles: styles)
        let overhead = TerminalScrollbackLine.arrayBufferOverheadBytes
        let expected = MemoryLayout<TerminalScrollbackLine>.stride
            + overhead + 5 * MemoryLayout<Unicode.Scalar>.stride
            + overhead + 3 * MemoryLayout<TerminalStyleRun>.stride
        #expect(line.byteEstimate == expected)
    }

    @Test(arguments: ["a中b", "e\u{301}x", "中", "ab\u{200D}c"])
    func rowWithWideOrClusterCellsKeepsPerCellArrays(text: String) {
        let styles = TerminalStyleTable()
        var emulator = TerminalEmulator(columns: Self.columns, rows: 1)
        emulator.feed(ScreenInput.text(text))
        let row = emulator.screen.row(at: 0)
        let line = TerminalScrollbackLine(row: row, styles: styles)
        #expect(line.widths.count == line.columns && line.scalarStarts.count == line.columns)
        #expect(line.widths.contains { $0 != .narrow } || line.scalars.count > line.columns)
        Self.expectReadsBack(line, row: row, styles: styles)
    }

    @Test func partsOfASimpleLineAreNormalised() {
        let scalars = ContiguousArray("xyz".unicodeScalars)
        let full = TerminalScrollbackLine(
            scalars: scalars,
            scalarStarts: [0, 1, 2],
            widths: [.narrow, .narrow, .narrow],
            styleRuns: [],
            linkRuns: [],
            wrapColumns: Self.columns,
            endsWithWrapPadding: false
        )
        var row = TerminalRow(columns: Self.columns)
        for (column, scalar) in scalars.enumerated() {
            row.writeNarrow(scalar, at: column, styleID: TerminalCell.defaultStyleID)
        }
        row.isSoftWrapped = true
        #expect(full == TerminalScrollbackLine(row: row, styles: TerminalStyleTable()))
        #expect(full.widths.isEmpty && full.scalarStarts.isEmpty && full.columns == 3)
    }

    @Test func emptyAndBlankRowsStoreNothing() {
        let line = TerminalScrollbackLine(row: TerminalRow(columns: Self.columns), styles: TerminalStyleTable())
        #expect(line == TerminalScrollbackLine())
        #expect(line.columns == 0 && line.characters(at: 0) == [TerminalCell.blankScalar] && line
            .width(at: 0) == .narrow)
    }

    /// Every stored column reads back the row's characters, width and style; past the stored cells, blanks.
    private static func expectReadsBack(_ line: TerminalScrollbackLine, row: TerminalRow, styles: TerminalStyleTable) {
        var kept = row.columns
        while kept > 0, row.cells[kept - 1].isDefaultBlank {
            kept -= 1
        }
        #expect(line.columns == kept)
        for column in 0 ..< row.columns {
            let cell = row.cells[column]
            let isStored = column < kept
            #expect(line.characters(at: column) == (isStored ? row.characters(at: column) : [TerminalCell.blankScalar]))
            #expect(line.width(at: column) == (isStored ? cell.width : .narrow))
            #expect(line.style(at: column) == (isStored ? styles.style(for: cell.styleID) : .default))
        }
    }
}
