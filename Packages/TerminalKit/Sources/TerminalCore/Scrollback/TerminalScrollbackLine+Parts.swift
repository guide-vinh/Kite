import Foundation

/// The parts of a scrollback line as separate arrays, unpacked from its `TerminalScrollbackLineData` (round B3 of
/// brief T17). Each call builds a new array: for tests and diagnostics, not for readers walking many lines.
extension TerminalScrollbackLine {
    /// The stored scalars, cell after cell (a wide tail has none).
    var scalars: ContiguousArray<Unicode.Scalar> {
        ContiguousArray((0 ..< data.scalarCount).map { data.scalar(at: $0) })
    }

    /// Per stored cell, the offset of its first scalar; empty on a simple line.
    var scalarStarts: ContiguousArray<UInt16> {
        ContiguousArray((0 ..< data.cellCount).map { UInt16(truncatingIfNeeded: data.scalarStart(ofCell: $0)) })
    }

    /// Per stored cell, its width; empty on a simple line.
    var widths: ContiguousArray<TerminalCellWidth> {
        ContiguousArray((0 ..< data.cellCount).map { data.width(ofCell: $0) })
    }

    /// The style runs in column order.
    var styleRuns: ContiguousArray<TerminalStyleRun> {
        ContiguousArray((0 ..< data.styleRunCount).compactMap { data.styleRun(at: $0) })
    }
}
