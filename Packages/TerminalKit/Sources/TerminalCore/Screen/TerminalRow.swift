import Foundation

/// One row of the screen grid: its cells, a cluster table for cells holding more than one scalar (base + marks or a
/// ZWJ sequence), and the soft-wrap mark (ADR 0031 D4).
///
/// The cluster table never holds more entries than the row has columns: when it is full, it is compacted to the
/// clusters cells still use before a new one is added. Each cluster holds at most `TerminalLimits.maxScalarsPerCell`
/// scalars.
public struct TerminalRow: Sendable {
    public internal(set) var cells: ContiguousArray<TerminalCell>
    /// Scalars of cluster cells, indexed by `TerminalCell.clusterIndex`. Entries no cell uses any more are left in
    /// place until the next compaction.
    var clusters: [[Unicode.Scalar]] = []
    /// True when the text continues on the next row because autowrap moved the cursor there.
    public internal(set) var isSoftWrapped = false
    /// Wrap padding (brief T13 item 6): the last cell is a default blank left empty because a wide character did not
    /// fit there and went to the next row. Set only together with `isSoftWrapped` (print and reflow); any edit that
    /// reaches the last column clears it. Reflow and the scrollback drop that cell when they join the rows.
    var hasWrapPadding = false
    /// The shell integration marks on this row (OSC 133, brief 49 Peer 1). Not part of `==` (they are not drawn);
    /// cleared by `reset(blank:)` and by an erase of the whole display (ED), kept by line edits (EL, ECH …).
    public internal(set) var shellMarks = TerminalShellRowMarks()

    /// A row of `columns` copies of `blank` (by default a space with the default style).
    init(columns: Int, blank: TerminalCell = .blank) {
        cells = ContiguousArray(repeating: blank, count: columns)
    }

    /// Makes this row equal to `TerminalRow(columns: columns, blank: blank)` while keeping its cell storage: every
    /// cell becomes `blank`, the cluster table is emptied and the wrap and shell marks are cleared.
    mutating func reset(blank: TerminalCell) {
        cells.withUnsafeMutableBufferPointer { buffer in
            buffer.update(repeating: blank)
        }
        clusters.removeAll()
        isSoftWrapped = false
        hasWrapPadding = false
        shellMarks = TerminalShellRowMarks()
    }

    /// The number of cells.
    public var columns: Int {
        cells.count
    }

    /// The scalars of `cell`, a cell of this row: its cluster, or its single scalar.
    public func characters(of cell: TerminalCell) -> [Unicode.Scalar] {
        if let index = cell.clusterIndex, index < clusters.count {
            return clusters[index]
        }
        if let scalar = cell.scalar {
            return [scalar]
        }
        return [TerminalCell.blankScalar]
    }

    /// The scalars of the cell at `column`.
    public func characters(at column: Int) -> [Unicode.Scalar] {
        characters(of: cells[column])
    }

    /// The text of `cell`, a cell of this row (a wide tail gives its blank).
    public func text(of cell: TerminalCell) -> String {
        var text = ""
        text.unicodeScalars.append(contentsOf: characters(of: cell))
        return text
    }
}

extension TerminalRow: Equatable {
    /// Rows are equal when they show the same thing: the same soft-wrap and wrap-padding marks and, per cell, the
    /// same width, style, link and scalars. Where a cluster lives in the table, and unused table entries, do not
    /// matter. The padding mark counts because it changes how the row joins the next one (reflow, brief T13).
    public static func == (lhs: TerminalRow, rhs: TerminalRow) -> Bool {
        guard lhs.isSoftWrapped == rhs.isSoftWrapped, lhs.hasWrapPadding == rhs.hasWrapPadding,
              lhs.cells.count == rhs.cells.count
        else {
            return false
        }
        for (left, right) in zip(lhs.cells, rhs.cells) {
            guard left.width == right.width, left.styleID == right.styleID, left.linkID == right.linkID,
                  lhs.characters(of: left) == rhs.characters(of: right)
            else {
                return false
            }
        }
        return true
    }
}
