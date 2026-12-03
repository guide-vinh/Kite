import Foundation

/// One line that scrolled off the top of the normal screen (ADR 0031 D4, TE-SCR-09).
///
/// It keeps the row's cells up to the last one that is not a blank with the default style (trailing default blanks
/// are trimmed), each cell's characters (clusters kept whole) and width, the soft-wrap mark, and the styles as runs
/// of `TerminalStyle` values and the hyperlinks as runs of `TerminalHyperlink` values (`TerminalScrollbackLine+Links`).
/// Columns past `columns` read as default blanks without a link. Characters, widths and style runs live in one
/// allocation (`TerminalScrollbackLineData`, round B3 of brief T17).
public struct TerminalScrollbackLine: Sendable, Equatable {
    /// Heap bytes the estimate adds per allocated array buffer (object header, count and capacity words).
    static let arrayBufferOverheadBytes = 32

    /// The scalars (cell after cell, a wide tail has none), the per-cell scalar offsets and widths, and the style
    /// runs. The per-cell parts are empty on a simple line (round B1 of brief T17): one where every stored cell is
    /// narrow and holds one scalar, so cell `i` is scalar `i`. Every line that is simple is stored that way (the
    /// initializers normalise), so equal lines have equal data. Style runs are in column order, the first starting at
    /// 0; none when every stored cell has the default style.
    private(set) var data = TerminalScrollbackLineData()
    /// Link runs in column order, the first starting at the first linked cell; empty when no stored cell has a link.
    private(set) var linkRuns: ContiguousArray<TerminalLinkRun> = []
    public private(set) var isSoftWrapped = false
    /// The row's last cell was wrap padding (`TerminalRow.hasWrapPadding`, brief T13); only on a soft-wrapped line.
    /// The padding cell itself is a default blank, so it is trimmed like one.
    private(set) var endsWithWrapPadding = false
    /// The row's width when the line is soft-wrapped (0 otherwise), so reflow knows how many trimmed default blanks
    /// sat between the stored cells and the next row (brief T13).
    private(set) var wrapColumns: UInt16 = 0
    /// The row's shell integration marks (brief 49 Peer 1). Declared last: its 4 bytes fill the padding after
    /// `wrapColumns`, so a line stays 32 bytes.
    public private(set) var shellMarks = TerminalShellRowMarks()

    /// An empty line.
    public init() {}

    /// Applies `change` to the line's shell marks (G7 settles an agent turn on a line already in the scrollback).
    mutating func updateShellMarks(_ change: (inout TerminalShellRowMarks) -> Void) {
        change(&shellMarks)
    }

    /// The stored form of `row`, its style ids resolved through `styles` and its link ids through `links`.
    init(row: TerminalRow, styles: TerminalStyleTable, links: TerminalHyperlinkTable = TerminalHyperlinkTable()) {
        shellMarks = row.shellMarks
        isSoftWrapped = row.isSoftWrapped
        endsWithWrapPadding = row.isSoftWrapped && row.hasWrapPadding
        wrapColumns = row.isSoftWrapped ? UInt16(truncatingIfNeeded: row.columns) : 0
        // Unsafe buffer reads: the generic `ContiguousArray` subscript dominates this per-cell loop in debug builds.
        row.cells.withUnsafeBufferPointer { cells in
            var end = cells.count
            while end > 0, cells[end - 1].isDefaultBlank {
                end -= 1
            }
            let kept = UnsafeBufferPointer(rebasing: cells[0 ..< end])
            if store(kept, of: row, styles: styles) {
                linkRuns = Self.linkRuns(of: kept, links: links)
            }
        }
    }

    /// A line from parts already in stored form (reflow builds them, `TerminalScrollbackLine+Reflow`).
    init(
        scalars: ContiguousArray<Unicode.Scalar>,
        scalarStarts: ContiguousArray<UInt16>,
        widths: ContiguousArray<TerminalCellWidth>,
        styleRuns: ContiguousArray<TerminalStyleRun>,
        linkRuns: ContiguousArray<TerminalLinkRun>,
        wrapColumns: Int?,
        endsWithWrapPadding: Bool,
        shellMarks: TerminalShellRowMarks = TerminalShellRowMarks()
    ) {
        self.shellMarks = shellMarks
        let isSimple = Self.isSimple(scalarCount: scalars.count, scalarStarts: scalarStarts, widths: widths)
        data = TerminalScrollbackLineData(
            scalars: scalars,
            starts: isSimple ? [] : scalarStarts,
            widths: isSimple ? [] : widths,
            runs: styleRuns
        )
        self.linkRuns = linkRuns
        isSoftWrapped = wrapColumns != nil
        self.wrapColumns = UInt16(truncatingIfNeeded: wrapColumns ?? 0)
        self.endsWithWrapPadding = wrapColumns != nil && endsWithWrapPadding
    }

    /// Stores `cells` (the row's cells up to the last kept one): characters, widths and style runs. A simple line
    /// (see `data`) stores only its scalars: the leading cells that are narrow with one scalar are copied into
    /// temporary storage in one pass, and the per-cell parts are made only when a cell after them is not. A `while`
    /// loop over locals: range iteration and member access are unspecialised calls in debug builds. Returns false
    /// when every cell has the default style and no link (then no style or link run exists, and neither is looked
    /// for).
    private mutating func store(
        _ cells: UnsafeBufferPointer<TerminalCell>,
        of row: TerminalRow,
        styles: TerminalStyleTable
    ) -> Bool {
        let count = cells.count
        return withUnsafeTemporaryAllocation(of: Unicode.Scalar.self, capacity: count) { buffer in
            let prefix = Self.copySimplePrefix(of: cells, into: buffer)
            let copied = UnsafeBufferPointer(rebasing: buffer[0 ..< prefix.count])
            guard prefix.count == count else {
                if let packed = Self.packedCells(cells, scalars: buffer, simplePrefix: prefix, styles: styles) {
                    data = packed.data
                    return packed.hasStyleOrLink
                }
                return storeCells(
                    cells, of: row, styles: styles, simplePrefix: copied, prefixHasStyleOrLink: prefix.hasStyleOrLink
                )
            }
            data = TerminalScrollbackLineData(
                scalars: copied,
                valueBits: prefix.valueBits,
                starts: [],
                widths: [],
                runs: prefix.hasStyleOrLink ? Self.styleRuns(of: cells, styles: styles) : []
            )
            return prefix.hasStyleOrLink
        }
    }

    /// Stores a line that is not simple and has a cluster cell (`packedCells` stores the others): its cells from the
    /// first one that is not narrow with one scalar on, after the `simplePrefix` scalars of the cells before it.
    /// Returns whether any cell has a style or a link, like `store`; style runs are looked for only then (G10a: most
    /// restored lines have neither).
    private mutating func storeCells(
        _ cells: UnsafeBufferPointer<TerminalCell>,
        of row: TerminalRow,
        styles: TerminalStyleTable,
        simplePrefix: UnsafeBufferPointer<Unicode.Scalar>,
        prefixHasStyleOrLink: Bool
    ) -> Bool {
        let count = cells.count
        var characters = ContiguousArray<Unicode.Scalar>()
        characters.reserveCapacity(count)
        characters.append(contentsOf: simplePrefix)
        var starts = ContiguousArray<UInt16>()
        var cellWidths = ContiguousArray<TerminalCellWidth>()
        Self.expand(simpleCount: simplePrefix.count, starts: &starts, widths: &cellWidths, capacity: count)
        // OR-ing the ids, as in `copySimplePrefix`: 0 only when every cell has the default style and no link.
        var styleIDs = TerminalCell.defaultStyleID
        var linkIDs = TerminalCell.noLinkID
        var column = simplePrefix.count
        while column < count {
            let cell = cells[column]
            styleIDs |= cell.styleID
            linkIDs |= cell.linkID
            starts.append(UInt16(characters.count))
            cellWidths.append(cell.width)
            if cell.isWideTail {
                // A wide tail stores no scalar.
            } else if let scalar = cell.scalar {
                characters.append(scalar)
            } else {
                characters.append(contentsOf: row.characters(of: cell))
            }
            column += 1
        }
        let hasStyleOrLink = prefixHasStyleOrLink || styleIDs != TerminalCell.defaultStyleID
            || linkIDs != TerminalCell.noLinkID
        data = TerminalScrollbackLineData(
            scalars: characters,
            starts: starts,
            widths: cellWidths,
            runs: hasStyleOrLink ? Self.styleRuns(of: cells, styles: styles) : []
        )
        return hasStyleOrLink
    }

    /// Copies the scalars of the leading cells that are narrow with one scalar into `buffer` (uninitialized). Returns
    /// how many it copied (at most `buffer.count`), whether any of them has a style or a link, and the bitwise OR of
    /// their scalar values (it picks the scalar width of `TerminalScrollbackLineData`).
    private static func copySimplePrefix(
        of cells: UnsafeBufferPointer<TerminalCell>,
        into buffer: UnsafeMutableBufferPointer<Unicode.Scalar>
    ) -> (count: Int, hasStyleOrLink: Bool, valueBits: UInt32) {
        let limit = min(cells.count, buffer.count)
        // OR-ing the ids works because the default style id and "no link" are both 0: the result is 0 only when
        // every id is.
        var styleIDs = TerminalCell.defaultStyleID
        var linkIDs = TerminalCell.noLinkID
        var valueBits: UInt32 = 0
        var column = 0
        while column < limit {
            // One subscript per cell: each is a call in debug builds.
            let cell = cells[column]
            guard case .narrow = cell.width, let scalar = cell.scalar else {
                break
            }
            buffer.initializeElement(at: column, to: scalar)
            valueBits |= scalar.value
            styleIDs |= cell.styleID
            linkIDs |= cell.linkID
            column += 1
        }
        return (column, styleIDs != TerminalCell.defaultStyleID || linkIDs != TerminalCell.noLinkID, valueBits)
    }

    /// One style run per change of style id (interned ids are unique per style), the first at column 0; none when
    /// every cell has the default style. The default run before the first styled cell is added when that cell is
    /// reached, so a line of default cells allocates nothing.
    static func styleRuns(
        of cells: UnsafeBufferPointer<TerminalCell>,
        styles: TerminalStyleTable
    ) -> ContiguousArray<TerminalStyleRun> {
        var runs = ContiguousArray<TerminalStyleRun>()
        // Exact capacity (round B3 of brief T17): growing by appends left up to half the buffer unused.
        runs.reserveCapacity(styleRunCount(of: cells))
        var previousID = TerminalCell.defaultStyleID
        var column = 0
        while column < cells.count {
            let id = cells[column].styleID
            if id != previousID {
                if runs.isEmpty, column > 0 {
                    runs.append(TerminalStyleRun(start: 0, style: .default))
                }
                previousID = id
                runs.append(TerminalStyleRun(start: UInt16(column), style: styles.style(for: id)))
            }
            column += 1
        }
        return runs
    }

    /// How many runs `styleRuns(of:styles:)` makes for `cells`: one per change of style id, plus the default run at
    /// column 0 when the first styled cell is not the first cell.
    private static func styleRunCount(of cells: UnsafeBufferPointer<TerminalCell>) -> Int {
        var count = 0
        var previousID = TerminalCell.defaultStyleID
        var column = 0
        while column < cells.count {
            let id = cells[column].styleID
            if id != previousID {
                count += count == 0 && column > 0 ? 2 : 1
                previousID = id
            }
            column += 1
        }
        return count
    }

    /// Fills the per-cell arrays for the first `simpleCount` cells of a line that turned out not to be simple.
    private static func expand(
        simpleCount: Int,
        starts: inout ContiguousArray<UInt16>,
        widths: inout ContiguousArray<TerminalCellWidth>,
        capacity: Int
    ) {
        starts.reserveCapacity(capacity)
        widths.reserveCapacity(capacity)
        // One loop for both: `append(contentsOf: repeatElement(...))` walks a generic iterator per element in debug
        // builds, the largest single cost of a restored tab's feed (G10a).
        var column = 0
        while column < simpleCount {
            starts.append(UInt16(column))
            widths.append(.narrow)
            column += 1
        }
    }

    /// True when the arrays describe a simple line (see `data`): one scalar per cell, every cell narrow.
    private static func isSimple(
        scalarCount: Int,
        scalarStarts: ContiguousArray<UInt16>,
        widths: ContiguousArray<TerminalCellWidth>
    ) -> Bool {
        guard widths.count == scalarCount, scalarStarts.count == scalarCount else {
            return false
        }
        var column = 0
        while column < scalarCount {
            guard case .narrow = widths[column], Int(scalarStarts[column]) == column else {
                return false
            }
            column += 1
        }
        return true
    }

    /// Drops the soft-wrap and wrap-padding marks: the row this line continued into was erased whole (brief T13 fix
    /// round 3). The stored cells are unchanged.
    mutating func clearSoftWrap() {
        isSoftWrapped = false
        endsWithWrapPadding = false
        wrapColumns = 0
    }
}
