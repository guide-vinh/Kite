import Foundation

/// Stores a line that is not simple and has no cluster cell (wide characters, the usual reason: CJK text, emoji)
/// without growing arrays (RESTOREPERF). The per-cell parts are written into temporary buffers sized for the row and
/// packed once; the older path appended each cell to three arrays, a generic call per cell in debug builds, which a
/// restored tab pays for every line that scrolls into the scrollback.
extension TerminalScrollbackLine {
    /// The stored data of `cells` and whether any cell has a style or a link, like `storeCells`; `nil` when a cell
    /// is a cluster (its characters may take more than one scalar, so `scalars` may be too small): the caller then
    /// stores the line the general way. `scalars` holds the `simplePrefix.count` scalars of the leading simple cells
    /// and has room for one per cell.
    static func packedCells(
        _ cells: UnsafeBufferPointer<TerminalCell>,
        scalars: UnsafeMutableBufferPointer<Unicode.Scalar>,
        simplePrefix: (count: Int, hasStyleOrLink: Bool, valueBits: UInt32),
        styles: TerminalStyleTable
    ) -> (data: TerminalScrollbackLineData, hasStyleOrLink: Bool)? {
        let count = cells.count
        return withUnsafeTemporaryAllocation(of: UInt16.self, capacity: count) { starts in
            withUnsafeTemporaryAllocation(of: TerminalCellWidth.self, capacity: count) { widths in
                var tally = (scalarCount: simplePrefix.count, valueBits: simplePrefix.valueBits, hasStyleOrLink: false)
                guard fillCells(cells, scalars: scalars, starts: starts, widths: widths, tally: &tally) else {
                    return nil
                }
                let hasStyleOrLink = simplePrefix.hasStyleOrLink || tally.hasStyleOrLink
                let data = TerminalScrollbackLineData(
                    scalars: UnsafeBufferPointer(rebasing: scalars[0 ..< tally.scalarCount]),
                    valueBits: tally.valueBits,
                    starts: UnsafeBufferPointer(starts),
                    widths: UnsafeBufferPointer(widths),
                    runs: hasStyleOrLink ? styleRuns(of: cells, styles: styles) : []
                )
                return (data, hasStyleOrLink)
            }
        }
    }

    /// Fills `starts` and `widths` for every cell (the leading `tally.scalarCount` cells are simple: cell `i` is
    /// scalar `i`) and adds the scalars of the cells after them to `scalars`; false at the first cluster cell. A
    /// `while` loop over locals: range iteration and member access are unspecialised calls in debug builds.
    private static func fillCells(
        _ cells: UnsafeBufferPointer<TerminalCell>,
        scalars: UnsafeMutableBufferPointer<Unicode.Scalar>,
        starts: UnsafeMutableBufferPointer<UInt16>,
        widths: UnsafeMutableBufferPointer<TerminalCellWidth>,
        tally: inout (scalarCount: Int, valueBits: UInt32, hasStyleOrLink: Bool)
    ) -> Bool {
        let count = cells.count
        var column = 0
        var stored = tally.scalarCount
        while column < stored {
            starts.initializeElement(at: column, to: UInt16(truncatingIfNeeded: column))
            widths.initializeElement(at: column, to: .narrow)
            column += 1
        }
        // OR-ing the ids, as in `copySimplePrefix`: 0 only when every cell has the default style and no link.
        var styleIDs = TerminalCell.defaultStyleID
        var linkIDs = TerminalCell.noLinkID
        var valueBits = tally.valueBits
        while column < count {
            let cell = cells[column]
            starts.initializeElement(at: column, to: UInt16(truncatingIfNeeded: stored))
            widths.initializeElement(at: column, to: cell.width)
            if !cell.isWideTail {
                // A wide tail stores no scalar; a cluster (no single scalar) goes the general way.
                guard let scalar = cell.scalar else {
                    return false
                }
                scalars.initializeElement(at: stored, to: scalar)
                valueBits |= scalar.value
                stored += 1
            }
            styleIDs |= cell.styleID
            linkIDs |= cell.linkID
            column += 1
        }
        tally = (stored, valueBits, styleIDs != TerminalCell.defaultStyleID || linkIDs != TerminalCell.noLinkID)
        return true
    }
}
