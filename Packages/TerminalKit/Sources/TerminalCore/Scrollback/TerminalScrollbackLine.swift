import Foundation

/// One line that scrolled off the top of the normal screen (ADR 0031 D4, TE-SCR-09).
///
/// It keeps the row's cells up to the last one that is not a blank with the default style (trailing default blanks
/// are trimmed), each cell's characters (clusters kept whole) and width, the soft-wrap mark, and the styles as runs
/// of `TerminalStyle` values and the hyperlinks as runs of `TerminalHyperlink` values (`TerminalScrollbackLine+Links`).
/// Columns past `columns` read as default blanks without a link.
public struct TerminalScrollbackLine: Sendable, Equatable {
    /// Heap bytes the estimate adds per allocated array buffer (object header, count and capacity words).
    static let arrayBufferOverheadBytes = 32

    /// The scalars of the stored cells, cell after cell (a wide tail has none).
    private(set) var scalars: ContiguousArray<Unicode.Scalar> = []
    /// Per stored cell, the offset of its first scalar in `scalars` (at most `maxColumns` × `maxScalarsPerCell`).
    private(set) var scalarStarts: ContiguousArray<UInt16> = []
    private(set) var widths: ContiguousArray<TerminalCellWidth> = []
    /// Style runs in column order, the first starting at 0; empty when every stored cell has the default style.
    private(set) var styleRuns: ContiguousArray<TerminalStyleRun> = []
    /// Link runs in column order, the first starting at the first linked cell; empty when no stored cell has a link.
    private(set) var linkRuns: ContiguousArray<TerminalLinkRun> = []
    public private(set) var isSoftWrapped = false
    /// The row's last cell was wrap padding (`TerminalRow.hasWrapPadding`, brief T13); only on a soft-wrapped line.
    /// The padding cell itself is a default blank, so it is trimmed like one.
    private(set) var endsWithWrapPadding = false
    /// The row's width when the line is soft-wrapped (0 otherwise), so reflow knows how many trimmed default blanks
    /// sat between the stored cells and the next row (brief T13).
    private(set) var wrapColumns: UInt16 = 0

    /// An empty line.
    public init() {}

    /// The stored form of `row`, its style ids resolved through `styles` and its link ids through `links`.
    init(row: TerminalRow, styles: TerminalStyleTable, links: TerminalHyperlinkTable = TerminalHyperlinkTable()) {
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
            store(kept, of: row, styles: styles)
            linkRuns = Self.linkRuns(of: kept, links: links)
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
        endsWithWrapPadding: Bool
    ) {
        self.scalars = scalars
        self.scalarStarts = scalarStarts
        self.widths = widths
        self.styleRuns = styleRuns
        self.linkRuns = linkRuns
        isSoftWrapped = wrapColumns != nil
        self.wrapColumns = UInt16(truncatingIfNeeded: wrapColumns ?? 0)
        self.endsWithWrapPadding = wrapColumns != nil && endsWithWrapPadding
    }

    /// Stores `cells` (the row's cells up to the last kept one): characters, widths and style runs, one run per
    /// change of style id (interned ids are unique per style), none when every cell has the default style. A
    /// `while` loop over locals: range iteration and member access are unspecialised calls in debug builds.
    private mutating func store(
        _ cells: UnsafeBufferPointer<TerminalCell>,
        of row: TerminalRow,
        styles: TerminalStyleTable
    ) {
        let count = cells.count
        var characters = ContiguousArray<Unicode.Scalar>()
        var starts = ContiguousArray<UInt16>()
        var cellWidths = ContiguousArray<TerminalCellWidth>()
        var runs = ContiguousArray<TerminalStyleRun>()
        characters.reserveCapacity(count)
        starts.reserveCapacity(count)
        cellWidths.reserveCapacity(count)
        var previousID = TerminalCell.defaultStyleID
        var hasStyle = false
        var column = 0
        while column < count {
            let cell = cells[column]
            starts.append(UInt16(characters.count))
            cellWidths.append(cell.width)
            if cell.styleID != previousID || column == 0 {
                previousID = cell.styleID
                hasStyle = hasStyle || previousID != TerminalCell.defaultStyleID
                runs.append(TerminalStyleRun(start: UInt16(column), style: styles.style(for: previousID)))
            }
            if cell.isWideTail {
                // A wide tail stores no scalar.
            } else if let scalar = cell.scalar {
                characters.append(scalar)
            } else {
                characters.append(contentsOf: row.characters(of: cell))
            }
            column += 1
        }
        scalars = characters
        scalarStarts = starts
        widths = cellWidths
        styleRuns = hasStyle ? runs : []
    }

    /// Drops the soft-wrap and wrap-padding marks: the row this line continued into was erased whole (brief T13 fix
    /// round 3). The stored cells are unchanged.
    mutating func clearSoftWrap() {
        isSoftWrapped = false
        endsWithWrapPadding = false
        wrapColumns = 0
    }

    /// The number of stored cells (the row's width with trailing default blanks trimmed).
    public var columns: Int {
        widths.count
    }

    /// The scalars of the cell at `column`: its character or cluster; a blank for a wide tail or past `columns`.
    public func characters(at column: Int) -> [Unicode.Scalar] {
        guard column >= 0, column < widths.count else {
            return [TerminalCell.blankScalar]
        }
        let start = Int(scalarStarts[column])
        let end = column + 1 < scalarStarts.count ? Int(scalarStarts[column + 1]) : scalars.count
        return start < end ? Array(scalars[start ..< end]) : [TerminalCell.blankScalar]
    }

    /// The width of the cell at `column`; narrow past `columns`.
    public func width(at column: Int) -> TerminalCellWidth {
        column >= 0 && column < widths.count ? widths[column] : .narrow
    }

    /// The style of the cell at `column`; the default past `columns`.
    public func style(at column: Int) -> TerminalStyle {
        guard column >= 0, column < widths.count else {
            return .default
        }
        var low = 0
        var high = styleRuns.count
        while low < high {
            let middle = (low + high) / 2
            if Int(styleRuns[middle].start) <= column {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low > 0 ? styleRuns[low - 1].style : .default
    }

    /// Bytes this line holds, for the scrollback byte cap: the line value itself, plus for each array that holds
    /// elements `arrayBufferOverheadBytes` and its element count × `MemoryLayout.stride`. Spare capacity (only when a
    /// line holds clusters) and allocator rounding are not counted.
    var byteEstimate: Int {
        Self.lineBytes + Self.bytes(of: scalars) + Self.bytes(of: scalarStarts) + Self.bytes(of: widths)
            + Self.bytes(of: styleRuns) + linkBytes
    }

    private static let lineBytes = MemoryLayout<TerminalScrollbackLine>.stride

    private static func bytes<Element>(of array: ContiguousArray<Element>) -> Int {
        array.isEmpty ? 0 : arrayBufferOverheadBytes + array.count * MemoryLayout<Element>.stride
    }
}
