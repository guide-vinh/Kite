import Foundation

/// Writing reflowed cells into a fresh row (brief T13). The row starts blank, so no wide pair is cut; each cluster
/// gets a table entry of its own, so the table never holds more entries than the row has columns.
extension TerminalRow {
    /// Writes `cell` at `column` (and its tail at `column + 1` when wide) with `styleID` and `linkID`.
    mutating func place(_ cell: ReflowCell, at column: Int, styleID: UInt32, linkID: UInt16) {
        let width: TerminalCellWidth = cell.isWide ? .wideHead : .narrow
        if let cluster = cell.cluster {
            clusters.append(cluster)
            var placed = TerminalCell(clusterIndex: clusters.count - 1, width: width)
            placed.styleID = styleID
            placed.linkID = linkID
            cells[column] = placed
        } else {
            cells[column] = TerminalCell(scalar: cell.scalar, width: width, styleID: styleID, linkID: linkID)
        }
        if cell.isWide {
            cells[column + 1] = TerminalCell(
                scalar: TerminalCell.blankScalar,
                width: .wideTail,
                styleID: styleID,
                linkID: linkID
            )
        }
    }

    /// Sets the style id (when given) and the link id (when given) of the cell at `column`, and of its tail when
    /// `isWide`.
    mutating func setIDs(at column: Int, isWide: Bool, styleID: UInt32?, linkID: UInt16?) {
        for index in column ..< column + (isWide ? UnicodeWidth.wide : UnicodeWidth.narrow) where index < cells.count {
            if let styleID {
                cells[index].styleID = styleID
            }
            if let linkID {
                cells[index].linkID = linkID
            }
        }
    }
}
