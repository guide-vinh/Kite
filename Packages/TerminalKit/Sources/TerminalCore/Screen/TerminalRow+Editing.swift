import Foundation

/// Cell edits that keep wide characters whole (TE-SCR-02) and the cluster table bounded (TE-SCR-03).
extension TerminalRow {
    /// Writes a one-column character with style `styleID` and link `linkID` at `column`; a wide character it partly
    /// covers is blanked (default style, no link).
    mutating func writeNarrow(
        _ scalar: Unicode.Scalar,
        at column: Int,
        styleID: UInt32,
        linkID: UInt16 = TerminalCell.noLinkID
    ) {
        blankCutPairs(first: column, end: column + 1, blank: .blank)
        cells[column] = TerminalCell(scalar: scalar, width: .narrow, styleID: styleID, linkID: linkID)
        clearWrapPadding(ifReaching: column + 1)
    }

    /// Writes a wide character with style `styleID` and link `linkID` at `column` (head) and `column + 1` (tail,
    /// same style and link); wide characters they partly cover are blanked (default style, no link). `column + 1`
    /// must be inside the row.
    mutating func writeWide(
        _ scalar: Unicode.Scalar,
        at column: Int,
        styleID: UInt32,
        linkID: UInt16 = TerminalCell.noLinkID
    ) {
        blankCutPairs(first: column, end: column + UnicodeWidth.wide, blank: .blank)
        cells[column] = TerminalCell(scalar: scalar, width: .wideHead, styleID: styleID, linkID: linkID)
        cells[column + 1] = TerminalCell(
            scalar: TerminalCell.blankScalar,
            width: .wideTail,
            styleID: styleID,
            linkID: linkID
        )
        clearWrapPadding(ifReaching: column + UnicodeWidth.wide)
    }

    /// Writes `bytes` (printable ASCII) as one-column characters from `column` on, like `writeNarrow` once per byte:
    /// only the two ends can cut a wide character (the cells between are all overwritten). Bytes past the row's end
    /// are not written; the caller passes at most `columns - column` of them.
    mutating func writeASCII(
        _ bytes: UnsafeBufferPointer<UInt8>,
        at column: Int,
        styleID: UInt32,
        linkID: UInt16
    ) {
        let end = column + bytes.count
        blankCutPairs(first: column, end: end, blank: .blank)
        cells.withUnsafeMutableBufferPointer { buffer in
            var index = max(column, 0)
            let last = min(end, buffer.count)
            while index < last {
                let scalar = Unicode.Scalar(bytes[index - column])
                buffer[index] = TerminalCell(scalar: scalar, width: .narrow, styleID: styleID, linkID: linkID)
                index += 1
            }
        }
        clearWrapPadding(ifReaching: end)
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
        clearWrapPadding(ifReaching: column + 1)
        guard TerminalLimits.maxScalarsPerCell > 1, let base = cell.scalar, let index = addCluster([base, scalar])
        else {
            return
        }
        cells[column].setClusterIndex(index)
    }

    /// Makes the one-column character at `column` the head of a wide pair (VS16, FR-TERM-50): `column + 1` becomes its
    /// tail with the same style and link; a wide character that cell started is blanked. `column + 1` must be inside
    /// the row.
    mutating func widen(at column: Int) {
        blankCutPairs(first: column + 1, end: column + UnicodeWidth.wide, blank: .blank)
        let head = cells[column]
        cells[column].width = .wideHead
        cells[column + 1] = TerminalCell(
            scalar: TerminalCell.blankScalar,
            width: .wideTail,
            styleID: head.styleID,
            linkID: head.linkID
        )
        clearWrapPadding(ifReaching: column + UnicodeWidth.wide)
    }

    /// Sets `range` (clamped to the row) to `blank`; a wide character the range cuts is blanked whole.
    mutating func erase(_ range: Range<Int>, blank: TerminalCell) {
        let clamped = range.clamped(to: 0 ..< cells.count)
        guard !clamped.isEmpty else {
            return
        }
        blankCutPairs(first: clamped.lowerBound, end: clamped.upperBound, blank: blank)
        for column in clamped {
            cells[column] = blank
        }
        clearWrapPadding(ifReaching: clamped.upperBound)
    }

    /// Inserts `count` copies of `blank` at `column`, shifting the rest right; cells pushed past the end are lost.
    mutating func insertBlanks(at column: Int, count: Int, blank: TerminalCell) {
        let count = min(count, cells.count - column)
        guard count > 0 else {
            return
        }
        blankCutPairs(first: column, end: column, blank: blank)
        hasWrapPadding = false
        cells.removeLast(count)
        cells.insert(contentsOf: repeatElement(blank, count: count), at: column)
        if let last = cells.indices.last, cells[last].width == .wideHead {
            cells[last] = blank
        }
    }

    /// Deletes `count` cells at `column`, shifting the rest left and filling the end with `blank`.
    mutating func deleteCells(at column: Int, count: Int, blank: TerminalCell) {
        let count = min(count, cells.count - column)
        guard count > 0 else {
            return
        }
        blankCutPairs(first: column, end: column + count, blank: blank)
        hasWrapPadding = false
        cells.removeSubrange(column ..< column + count)
        cells.append(contentsOf: repeatElement(blank, count: count))
    }

    /// Sets both halves of a wide pair that the columns `first ..< end` cut (one half inside, one outside) to
    /// `blank`. An empty range (`first == end`) cuts a pair whose tail is at `first`. Plain bounds instead of a
    /// `Range`, whose generic members are unspecialised calls on the print path in debug builds.
    mutating func blankCutPairs(first: Int, end: Int, blank: TerminalCell) {
        // `if case` instead of `==`: the Equatable witness is a dynamic call per character in debug builds.
        if first > 0, first < cells.count, case .wideTail = cells[first].width {
            cells[first - 1] = blank
            cells[first] = blank
        }
        let last = end - 1
        if end > first, last + 1 < cells.count, case .wideHead = cells[last].width {
            cells[last] = blank
            cells[last + 1] = blank
        }
    }

    /// Clears the wrap-padding mark when an edit reaches the last column (`end` is one past the last column edited):
    /// the last cell is no longer the blank the wrap left.
    mutating func clearWrapPadding(ifReaching end: Int) {
        if end >= cells.count {
            hasWrapPadding = false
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
    mutating func compactClusters() {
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
