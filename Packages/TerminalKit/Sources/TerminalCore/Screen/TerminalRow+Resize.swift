import Foundation

/// Changing a row's width without reflow (brief T4 round B item 8; T13 adds reflow for the normal screen).
extension TerminalRow {
    /// Crops or pads the row to `newColumns` cells (≥ 1). A wide character cut at the new edge is blanked; the
    /// cluster table is compacted when it would hold more entries than the new width. The soft-wrap mark is kept.
    mutating func resize(columns newColumns: Int) {
        let oldColumns = cells.count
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
