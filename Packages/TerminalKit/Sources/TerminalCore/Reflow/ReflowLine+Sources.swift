import Foundation

/// Gathering a logical line from grid rows and scrollback lines (brief T13 item 3). Each source adds its columns one
/// to one, except a wrap-padding cell, which is dropped.
extension ReflowLine {
    /// Appends the cells of the grid row `row`, resolving its style ids through `styles`; a grid cell's link key is
    /// its link id. A wide head and its tail become one wide cell; a tail without its head (never expected) a blank.
    mutating func append(row: TerminalRow, styles: TerminalStyleTable) {
        merge(row.shellMarks)
        let cells = row.cells
        var end = cells.count
        if row.isSoftWrapped, row.hasWrapPadding, end > 0, cells[end - 1].isDefaultBlank {
            end -= 1
        }
        var column = 0
        while column < end {
            let source = cells[column]
            var cell = ReflowCell.blank
            cell.style = styles.style(for: source.styleID)
            cell.linkKey = ReflowLinkKeys.key(forLinkID: source.linkID)
            column += 1
            switch source.width {
            case .wideTail:
                append(cell)
                continue
            case .wideHead where column < cells.count && cells[column].isWideTail:
                cell.isWide = true
                column += 1
            case .wideHead, .narrow:
                break
            }
            if let scalar = source.scalar {
                cell.scalar = scalar
            } else {
                let cluster = row.characters(of: source)
                cell.scalar = cluster.first ?? TerminalCell.blankScalar
                cell.cluster = cluster.count > 1 ? cluster : nil
            }
            append(cell)
        }
    }

    /// Appends the cells of the scrollback line `line`; each of its link runs gets a key from `keys`. A soft-wrapped
    /// line also adds the default blanks trimmed from its end, up to its row's width less any padding.
    mutating func append(scrollbackLine line: TerminalScrollbackLine, keys: inout ReflowLinkKeys) {
        let start = columns
        merge(line.shellMarks)
        line.appendCells(to: &self, keys: &keys)
        if line.isSoftWrapped {
            let padding = line.endsWithWrapPadding ? 1 : 0
            padBlanks(through: start + Int(line.wrapColumns) - padding)
        }
    }
}
