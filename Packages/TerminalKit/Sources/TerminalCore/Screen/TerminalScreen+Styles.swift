import Foundation

/// SGR on the screen, style interning with compaction, and background-colour erase (brief T6 items 3–6).
extension TerminalScreen {
    /// The style of the cell at `row`, `column` (0-based, must be inside the grid).
    public func style(atRow row: Int, column: Int) -> TerminalStyle {
        styles.style(for: grid[row].cells[column].styleID)
    }

    /// The style of `cell`, a cell of this screen.
    public func style(of cell: TerminalCell) -> TerminalStyle {
        styles.style(for: cell.styleID)
    }

    /// The style of the characters printed next.
    public var currentStyle: TerminalStyle {
        styles.style(for: currentStyleID)
    }

    /// SGR: applies `parameters` to the current style. The cursor and the pending-wrap flag are untouched.
    mutating func selectGraphicRendition(_ parameters: [CSIParameter]) {
        var style = currentStyle
        style.applySGR(parameters)
        currentStyleID = internStyle(style)
    }

    /// The blank that erase, insert, delete and scroll operations write: only the current background
    /// (background-colour erase, xterm).
    mutating func eraseCell() -> TerminalCell {
        let style = currentStyle
        guard style.background != .default else {
            return .blank
        }
        return .blank(styleID: internStyle(style.eraseStyle))
    }

    /// Cell writes between two compactions, in screens: one per grid (normal and alternate), so that the cells
    /// written pay for the scan of both grids that the next compaction does.
    static let styleCompactionScreensPerRun = 2

    /// The most cell writes ever needed before a compaction; counting stops there, so the counter never overflows.
    static let maxStyleCompactionWrites = styleCompactionScreensPerRun * TerminalLimits.maxColumns *
        TerminalLimits.maxRows

    /// The id of `style`. When the table is full it is compacted first (`compactStyles()`) if compaction is due
    /// (`isStyleCompactionDue`); when it is still full, the default id is used and `droppedStyleCount` grows.
    mutating func internStyle(_ style: TerminalStyle) -> UInt32 {
        if let id = styles.id(for: style) {
            return id
        }
        if isStyleCompactionDue {
            compactStyles()
            if let id = styles.id(for: style) {
                return id
            }
        }
        droppedStyleCount += 1
        return TerminalCell.defaultStyleID
    }

    /// Amortised compaction (TE-SEC-06): the first compaction runs at once (the table may be full of dead styles);
    /// each later one only after `styleCompactionScreensPerRun × columns × rows` cell writes since the previous
    /// one. A compaction scans both grids, so its cost is then O(1) per cell write; without new writes no cell
    /// changed, so it could not free more than the previous one did.
    var isStyleCompactionDue: Bool {
        styleCompactionCount == 0 ||
            cellWritesSinceStyleCompaction >= Self.styleCompactionScreensPerRun * columns * rows
    }

    /// Counts `count` cells written or blanked (print, erase, insert, delete, scroll-in, DECALN), for the style and
    /// the link table compactions and for the work bound of a bounded feed (`noteWork(_:)`).
    mutating func noteCellWrites(_ count: Int) {
        noteWork(count)
        if cellWritesSinceStyleCompaction < Self.maxStyleCompactionWrites {
            cellWritesSinceStyleCompaction += count
        }
        hyperlinks.noteCellWrites(count, cap: Self.maxStyleCompactionWrites)
    }

    /// Keeps only the styles used by cells of both grids, the current style and both saved cursors, and renumbers
    /// every id that refers to them.
    mutating func compactStyles() {
        var used = [Bool](repeating: false, count: styles.count)
        for grid in [grid, inactiveGrid] {
            for row in grid {
                for cell in row.cells where Int(cell.styleID) < used.count {
                    used[Int(cell.styleID)] = true
                }
            }
        }
        let cursorIDs = [currentStyleID, savedCursor?.styleID, inactiveSavedCursor?.styleID].compactMap(\.self)
        for id in cursorIDs where Int(id) < used.count {
            used[Int(id)] = true
        }
        let remap = styles.compact(keeping: used)
        Self.remapStyles(in: &grid, remap)
        Self.remapStyles(in: &inactiveGrid, remap)
        currentStyleID = Self.remapped(currentStyleID, remap)
        if let id = savedCursor?.styleID {
            savedCursor?.styleID = Self.remapped(id, remap)
        }
        if let id = inactiveSavedCursor?.styleID {
            inactiveSavedCursor?.styleID = Self.remapped(id, remap)
        }
        styleCompactionCount += 1
        cellWritesSinceStyleCompaction = 0
    }

    private static func remapStyles(in grid: inout ContiguousArray<TerminalRow>, _ remap: [UInt32]) {
        for rowIndex in grid.indices {
            for column in grid[rowIndex].cells.indices {
                let id = grid[rowIndex].cells[column].styleID
                if id != TerminalCell.defaultStyleID {
                    grid[rowIndex].cells[column].styleID = remapped(id, remap)
                }
            }
        }
    }

    /// The new id of `id`; an id outside the map (never held by the table) becomes the default.
    private static func remapped(_ id: UInt32, _ remap: [UInt32]) -> UInt32 {
        Int(id) < remap.count ? remap[Int(id)] : TerminalCell.defaultStyleID
    }
}
