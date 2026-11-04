import Foundation

/// Cell edits that keep wide characters whole (TE-SCR-02) and the cluster table bounded (TE-SCR-03).
extension TerminalRow {
    /// Writes a one-column character at `column`; a wide character it partly covers is blanked.
    mutating func writeNarrow(_ scalar: Unicode.Scalar, at column: Int) {
        blankCutPairs(first: column, end: column + 1)
        cells[column] = TerminalCell(scalar: scalar, width: .narrow)
    }

    /// Writes a wide character at `column` (head) and `column + 1` (tail); wide characters they partly cover are
    /// blanked. `column + 1` must be inside the row.
    mutating func writeWide(_ scalar: Unicode.Scalar, at column: Int) {
        blankCutPairs(first: column, end: column + UnicodeWidth.wide)
        cells[column] = TerminalCell(scalar: scalar, width: .wideHead)
        cells[column + 1] = .wideTail
    }

    /// Adds `scalar` to the characters of the cell at `column`; dropped when the cluster is full.
    mutating func join(_ scalar: Unicode.Scalar, at column: Int) {
        let cell = cells[column]
        if let index = cell.clusterIndex, index < clusters.count {
            if clusters[index].count < TerminalLimits.maxScalarsPerCell {
                clusters[index].append(scalar)
            }
            return
        }
        guard TerminalLimits.maxScalarsPerCell > 1, let base = cell.scalar, let index = addCluster([base, scalar])
        else {
            return
        }
        cells[column].setClusterIndex(index)
    }

    /// Blanks `range` (clamped to the row); a wide character the range cuts is blanked whole.
    mutating func erase(_ range: Range<Int>) {
        let clamped = range.clamped(to: 0 ..< cells.count)
        guard !clamped.isEmpty else {
            return
        }
        blankCutPairs(first: clamped.lowerBound, end: clamped.upperBound)
        for column in clamped {
            cells[column] = .blank
        }
    }

    /// Inserts `count` blank cells at `column`, shifting the rest right; cells pushed past the end are lost.
    mutating func insertBlanks(at column: Int, count: Int) {
        let count = min(count, cells.count - column)
        guard count > 0 else {
            return
        }
        blankCutPairs(first: column, end: column)
        cells.removeLast(count)
        cells.insert(contentsOf: repeatElement(TerminalCell.blank, count: count), at: column)
        if let last = cells.indices.last, cells[last].width == .wideHead {
            cells[last] = .blank
        }
    }

    /// Deletes `count` cells at `column`, shifting the rest left and filling the end with blanks.
    mutating func deleteCells(at column: Int, count: Int) {
        let count = min(count, cells.count - column)
        guard count > 0 else {
            return
        }
        blankCutPairs(first: column, end: column + count)
        cells.removeSubrange(column ..< column + count)
        cells.append(contentsOf: repeatElement(TerminalCell.blank, count: count))
    }

    /// Blanks a wide pair that the columns `first ..< end` cut (one half inside, one outside), both halves. An
    /// empty range (`first == end`) cuts a pair whose tail is at `first`. Plain bounds instead of a `Range`, whose
    /// generic members are unspecialised calls on the print path in debug builds.
    private mutating func blankCutPairs(first: Int, end: Int) {
        // `if case` instead of `==`: the Equatable witness is a dynamic call per character in debug builds.
        if first > 0, first < cells.count, case .wideTail = cells[first].width {
            cells[first - 1] = .blank
            cells[first] = .blank
        }
        let last = end - 1
        if end > first, last + 1 < cells.count, case .wideHead = cells[last].width {
            cells[last] = .blank
            cells[last + 1] = .blank
        }
    }

    /// Stores a new cluster and returns its index, compacting the table first when it is full. `nil` only if the
    /// table is still full after compaction (cannot happen while the joining cell holds a single scalar).
    private mutating func addCluster(_ scalars: [Unicode.Scalar]) -> Int? {
        if clusters.count >= cells.count {
            compactClusters()
        }
        guard clusters.count < cells.count else {
            return nil
        }
        clusters.append(scalars)
        return clusters.count - 1
    }

    /// Keeps only the clusters cells still use, renumbered in column order.
    private mutating func compactClusters() {
        var kept: [[Unicode.Scalar]] = []
        for column in cells.indices {
            guard let index = cells[column].clusterIndex, index < clusters.count else {
                continue
            }
            kept.append(clusters[index])
            cells[column].setClusterIndex(kept.count - 1)
        }
        clusters = kept
    }
}
