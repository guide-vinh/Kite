import Foundation

/// Changing a row's width without reflow (brief T4 round B item 8): the alternate screen's rows on a width change
/// (brief T13 reflows the normal screen instead).
extension TerminalRow {
    /// Crops or pads the row to `newColumns` cells (≥ 1). A wide character cut at the new edge is blanked; the
    /// cluster table is compacted when it would hold more entries than the new width. The soft-wrap mark is kept;
    /// the wrap-padding mark is cleared when the width changes (the last column is another cell).
    mutating func resize(columns newColumns: Int) {
        let oldColumns = cells.count
        if newColumns != oldColumns {
            hasWrapPadding = false
        }
        if newColumns < oldColumns {
            cells.removeLast(oldColumns - newColumns)
            let last = newColumns - 1
            if case .wideHead = cells[last].width {
                cells[last] = .blank
            }
            if clusters.count > newColumns {
                compactClusters()
            }
        } else if newColumns > oldColumns {
            cells.append(contentsOf: repeatElement(TerminalCell.blank, count: newColumns - oldColumns))
        }
    }
}
