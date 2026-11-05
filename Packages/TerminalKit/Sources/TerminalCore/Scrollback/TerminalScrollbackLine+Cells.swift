import Foundation

/// Reading a scrollback line's stored cells: count, characters, widths and styles (split from
/// `TerminalScrollbackLine` in round B3 of brief T17).
public extension TerminalScrollbackLine {
    /// The number of stored cells (the row's width with trailing default blanks trimmed).
    var columns: Int {
        data.cellCount == 0 ? data.scalarCount : data.cellCount
    }

    /// The offsets in the stored scalars of the scalars of the cell at `column`, which must be in `0 ..< columns`;
    /// empty for a wide tail.
    internal func scalarRange(at column: Int) -> Range<Int> {
        if data.cellCount == 0 {
            return column ..< column + 1
        }
        let start = data.scalarStart(ofCell: column)
        let end = column + 1 < data.cellCount ? data.scalarStart(ofCell: column + 1) : data.scalarCount
        return start ..< max(start, end)
    }

    /// The stored scalars in `range` (offsets from `scalarRange(at:)`).
    internal func storedScalars(in range: Range<Int>) -> [Unicode.Scalar] {
        range.map { data.scalar(at: $0) }
    }

    /// The scalars of the cell at `column`: its character or cluster; a blank for a wide tail or past `columns`.
    func characters(at column: Int) -> [Unicode.Scalar] {
        guard column >= 0, column < columns else {
            return [TerminalCell.blankScalar]
        }
        if data.cellCount == 0 {
            return [data.scalar(at: column)]
        }
        let range = scalarRange(at: column)
        return range.isEmpty ? [TerminalCell.blankScalar] : storedScalars(in: range)
    }

    /// The width of the cell at `column`; narrow past `columns`.
    func width(at column: Int) -> TerminalCellWidth {
        data.width(ofCell: column)
    }

    /// The style of the cell at `column`; the default past `columns`.
    func style(at column: Int) -> TerminalStyle {
        guard column >= 0, column < columns else {
            return .default
        }
        var low = 0
        var high = data.styleRunCount
        while low < high {
            let middle = (low + high) / 2
            if data.styleRunStart(at: middle) <= column {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return data.style(ofRun: low - 1) ?? .default
    }

    /// Bytes this line holds, for the scrollback byte cap: the line value itself, plus for each part that holds
    /// elements `arrayBufferOverheadBytes` and its element count × `MemoryLayout.stride` (scalars as `Unicode.Scalar`,
    /// starts as `UInt16`, widths, `TerminalStyleRun`). Since round B3 of brief T17 the parts share one allocation and
    /// scalars may be stored in 1 or 2 bytes, so this is an upper bound of the stored bytes: it counts a header per
    /// part instead of one, and 4 bytes per scalar; that slack covers most allocator rounding (estimate against
    /// `phys_footprint` in docs/slp/reports/T17-performance.md).
    internal var byteEstimate: Int {
        Self.lineBytes + Self.bytes(count: data.scalarCount, stride: MemoryLayout<Unicode.Scalar>.stride)
            + Self.bytes(count: data.cellCount, stride: MemoryLayout<UInt16>.stride)
            + Self.bytes(count: data.cellCount, stride: MemoryLayout<TerminalCellWidth>.stride)
            + Self.bytes(count: data.styleRunCount, stride: MemoryLayout<TerminalStyleRun>.stride) + linkBytes
    }

    private static var lineBytes: Int {
        MemoryLayout<TerminalScrollbackLine>.stride
    }

    private static func bytes(count: Int, stride: Int) -> Int {
        count == 0 ? 0 : arrayBufferOverheadBytes + count * stride
    }
}
