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
    /// Empty, like `widths`, on a simple line.
    private(set) var scalarStarts: ContiguousArray<UInt16> = []
    /// Per stored cell, its width. Empty on a simple line (round B1 of brief T17): one where every stored cell is
    /// narrow and holds one scalar, so cell `i` is `scalars[i]`. Every line that is simple is stored that way (the
    /// initializers normalise), so equal lines have equal arrays.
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
        endsWithWrapPadding: Bool
    ) {
        self.scalars = scalars
        if !Self.isSimple(scalarCount: scalars.count, scalarStarts: scalarStarts, widths: widths) {
            self.scalarStarts = scalarStarts
            self.widths = widths
        }
        self.styleRuns = styleRuns
        self.linkRuns = linkRuns
        isSoftWrapped = wrapColumns != nil
        self.wrapColumns = UInt16(truncatingIfNeeded: wrapColumns ?? 0)
        self.endsWithWrapPadding = wrapColumns != nil && endsWithWrapPadding
    }

    /// Stores `cells` (the row's cells up to the last kept one): characters, widths and style runs. A simple line
    /// (see `widths`) stores only its scalars: the leading cells that are narrow with one scalar are copied into the
    /// scalar array in one pass, and the per-cell arrays are filled in only when a cell after them is not. A `while`
    /// loop over locals: range iteration and member access are unspecialised calls in debug builds. Returns false
    /// when the line is simple and every cell has the default style and no link (then no style or link run exists,
    /// and neither is looked for).
    private mutating func store(
        _ cells: UnsafeBufferPointer<TerminalCell>,
        of row: TerminalRow,
        styles: TerminalStyleTable
    ) -> Bool {
        let count = cells.count
        var characters = ContiguousArray<Unicode.Scalar>()
        characters.reserveCapacity(count)
        // The simple prefix is gathered in temporary (stack) storage and appended in one copy: cheaper than an append
        // per cell, and than `init(unsafeUninitializedCapacity:)`, whose unspecialised path looks up the array's
        // type metadata on every call.
        let prefix = withUnsafeTemporaryAllocation(of: Unicode.Scalar.self, capacity: count) { buffer in
            let prefix = Self.copySimplePrefix(of: cells, into: buffer)
            characters.append(contentsOf: UnsafeBufferPointer(rebasing: buffer[0 ..< prefix.count]))
            return prefix
        }
        let simpleCount = prefix.count
        if simpleCount == count, !prefix.hasStyleOrLink {
            scalars = characters
            return false
        }
        styleRuns = Self.styleRuns(of: cells, styles: styles)
        guard simpleCount < count else {
            scalars = characters
            return true
        }
        var starts = ContiguousArray<UInt16>()
        var cellWidths = ContiguousArray<TerminalCellWidth>()
        Self.expand(simpleCount: simpleCount, starts: &starts, widths: &cellWidths, capacity: count)
        var column = simpleCount
        while column < count {
            let cell = cells[column]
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
        scalars = characters
        scalarStarts = starts
        widths = cellWidths
        return true
    }

    /// Copies the scalars of the leading cells that are narrow with one scalar into `buffer` (uninitialized). Returns
    /// how many it copied (at most `buffer.count`) and whether any of them has a style or a link.
    private static func copySimplePrefix(
        of cells: UnsafeBufferPointer<TerminalCell>,
        into buffer: UnsafeMutableBufferPointer<Unicode.Scalar>
    ) -> (count: Int, hasStyleOrLink: Bool) {
        let limit = min(cells.count, buffer.count)
        // OR-ing the ids works because the default style id and "no link" are both 0: the result is 0 only when
        // every id is.
        var styleIDs = TerminalCell.defaultStyleID
        var linkIDs = TerminalCell.noLinkID
        var column = 0
        while column < limit, case .narrow = cells[column].width, let scalar = cells[column].scalar {
            buffer.initializeElement(at: column, to: scalar)
            styleIDs |= cells[column].styleID
            linkIDs |= cells[column].linkID
            column += 1
        }
        return (column, styleIDs != TerminalCell.defaultStyleID || linkIDs != TerminalCell.noLinkID)
    }

    /// One style run per change of style id (interned ids are unique per style), the first at column 0; none when
    /// every cell has the default style. The default run before the first styled cell is added when that cell is
    /// reached, so a line of default cells allocates nothing.
    private static func styleRuns(
        of cells: UnsafeBufferPointer<TerminalCell>,
        styles: TerminalStyleTable
    ) -> ContiguousArray<TerminalStyleRun> {
        var runs = ContiguousArray<TerminalStyleRun>()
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

    /// Fills the per-cell arrays for the first `simpleCount` cells of a line that turned out not to be simple.
    private static func expand(
        simpleCount: Int,
        starts: inout ContiguousArray<UInt16>,
        widths: inout ContiguousArray<TerminalCellWidth>,
        capacity: Int
    ) {
        starts.reserveCapacity(capacity)
        widths.reserveCapacity(capacity)
        var column = 0
        while column < simpleCount {
            starts.append(UInt16(column))
            column += 1
        }
        widths.append(contentsOf: repeatElement(.narrow, count: simpleCount))
    }

    /// True when the arrays describe a simple line (see `widths`): one scalar per cell, every cell narrow.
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

    /// The number of stored cells (the row's width with trailing default blanks trimmed).
    public var columns: Int {
        widths.isEmpty ? scalars.count : widths.count
    }

    /// The scalars of the cell at `column`: its character or cluster; a blank for a wide tail or past `columns`.
    public func characters(at column: Int) -> [Unicode.Scalar] {
        guard column >= 0, column < columns else {
            return [TerminalCell.blankScalar]
        }
        if widths.isEmpty {
            return [scalars[column]]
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
        guard column >= 0, column < columns else {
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
