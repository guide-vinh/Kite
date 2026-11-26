import Foundation

/// The printable-ASCII fast path of the print path (round B1 of brief T17): a run of printable ASCII is written row
/// segment by row segment (one row access, one dirty mark and one cursor advance per segment) instead of one cell at
/// a time. The result is the same as `printRun(_:)` with the bytes as scalars: same cells, styles, links, wrap marks,
/// cursor, pending-wrap flag, dirty rows, cell-write counts and print state.
extension TerminalScreen: VTParserTarget {
    /// Prints `bytes` (printable ASCII only) as a print run.
    mutating func printASCII(_ bytes: UnsafeBufferPointer<UInt8>) {
        guard !bytes.isEmpty else {
            return
        }
        if charsets.isSpecialGraphicsActive || modes.insert {
            // DEC Special Graphics maps some ASCII to other scalars and insert mode shifts the row per character:
            // both go through the general path.
            for byte in bytes {
                printScalar(charsets.isSpecialGraphicsActive
                    ? DECSpecialGraphics.map(Unicode.Scalar(byte)) : Unicode.Scalar(byte))
            }
            lastActionWasPrint = true
            return
        }
        var index = 0
        if joinsNextScalar {
            // The scalar after a ZWJ joins that cluster: the general path handles it, and clears the flag.
            printScalar(Unicode.Scalar(bytes[0]))
            index = 1
        }
        while index < bytes.count {
            index += printASCIISegment(bytes, from: index)
        }
        lastActionWasPrint = true
    }

    /// Writes as many of `bytes[start...]` as fit on the cursor's row (wrapping first when a wrap is pending) and
    /// advances the cursor; returns how many bytes it wrote (at least 1).
    private mutating func printASCIISegment(_ bytes: UnsafeBufferPointer<UInt8>, from start: Int) -> Int {
        if isWrapPending {
            wrapToNextRow()
        }
        if agentTurnWindow != nil {
            noteAgentTurnPrint()
        }
        let column = cursor.column
        let count = min(columns - column, bytes.count - start)
        grid[cursor.row].writeASCII(
            UnsafeBufferPointer(rebasing: bytes[start ..< start + count]),
            at: column,
            styleID: currentStyleID,
            linkID: currentLinkID
        )
        noteCellWrites(count)
        markDirty(cursor.row)
        let lastColumn = column + count - 1
        lastGraphicColumn = lastColumn
        lastPrintedScalar = Unicode.Scalar(bytes[start + count - 1])
        advance(by: count)
        return count
    }
}
