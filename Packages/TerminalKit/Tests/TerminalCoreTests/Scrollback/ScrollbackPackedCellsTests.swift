@testable import TerminalCore
import Testing

/// RESTOREPERF: a line with wide characters and no cluster is stored through `packedCells` (buffers, no growing
/// arrays). It must equal the same line built from its parts, the form every other path produces.
struct ScrollbackPackedCellsTests {
    private static let columns = 12

    @Test(arguments: ["a中b", "中", "ab日本語x", "Tiếng 日本 😀z", "中\u{1F600}"])
    func wideLineEqualsTheLineBuiltFromItsParts(text: String) {
        var emulator = TerminalEmulator(columns: Self.columns, rows: 1)
        // A style on part of the line, so the style runs are built too.
        emulator.feed(ScreenInput.text("\u{1B}[31m" + text.prefix(1) + "\u{1B}[m" + text.dropFirst()))
        let row = emulator.screen.row(at: 0)
        let styles = emulator.screen.styles
        let line = TerminalScrollbackLine(row: row, styles: styles)
        #expect(line == Self.lineFromParts(of: row, styles: styles))
        #expect(line.widths.contains(.wideHead))
    }

    @Test func aClusterCellAfterAWideOneStillStoresEveryScalar() {
        var emulator = TerminalEmulator(columns: Self.columns, rows: 1)
        emulator.feed(ScreenInput.text("中e\u{301}x"))
        let row = emulator.screen.row(at: 0)
        let line = TerminalScrollbackLine(row: row, styles: emulator.screen.styles)
        #expect(line == Self.lineFromParts(of: row, styles: emulator.screen.styles))
        #expect(line.characters(at: 2) == ["e", "\u{301}"])
    }

    /// The row's stored cells (trailing default blanks trimmed) as parts, through the reflow initializer.
    private static func lineFromParts(of row: TerminalRow, styles: TerminalStyleTable) -> TerminalScrollbackLine {
        var kept = row.columns
        while kept > 0, row.cells[kept - 1].isDefaultBlank {
            kept -= 1
        }
        var scalars = ContiguousArray<Unicode.Scalar>()
        var starts = ContiguousArray<UInt16>()
        var widths = ContiguousArray<TerminalCellWidth>()
        var runs = ContiguousArray<TerminalStyleRun>()
        for column in 0 ..< kept {
            let cell = row.cells[column]
            starts.append(UInt16(scalars.count))
            widths.append(cell.width)
            if !cell.isWideTail {
                scalars.append(contentsOf: row.characters(at: column))
            }
            if cell.styleID != (column == 0 ? TerminalCell.defaultStyleID : row.cells[column - 1].styleID) {
                if runs.isEmpty, column > 0 {
                    runs.append(TerminalStyleRun(start: 0, style: .default))
                }
                runs.append(TerminalStyleRun(start: UInt16(column), style: styles.style(for: cell.styleID)))
            }
        }
        return TerminalScrollbackLine(
            scalars: scalars, scalarStarts: starts, widths: widths, styleRuns: runs, linkRuns: [],
            wrapColumns: row.isSoftWrapped ? row.columns : nil, endsWithWrapPadding: false
        )
    }
}
