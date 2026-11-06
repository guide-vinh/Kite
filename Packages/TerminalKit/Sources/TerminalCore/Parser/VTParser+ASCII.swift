import Foundation

/// The printable-ASCII fast path (round B1 of brief T17): in the ground state with no partial UTF-8 character, a run
/// of printable ASCII bytes goes to the target in one call, as a slice of the input, instead of one scalar at a time
/// through `pendingPrintRun` and a `.printRun` action.
extension VTParser {
    /// Parses `buffer` like `feed(_:into:)`, delivering actions to `target.apply(_:)` and printable-ASCII runs to
    /// `target.printASCII(_:)`. Scalars already pending are handed over first, so the target sees the same print
    /// sequence in the same order. Every index stays below `buffer.count`.
    ///
    /// Stops early, after at least one byte, once `target.isWorkBudgetSpent`; returns how many bytes it parsed. The
    /// caller feeds the rest later: a stop is the same as a split of the input there.
    @discardableResult
    mutating func feed(_ buffer: UnsafeBufferPointer<UInt8>, into target: inout some VTParserTarget) -> Int {
        let count = buffer.count
        var index = 0
        while index < count {
            let byte = buffer[index]
            if state == .ground, ParserByte.isPrintableASCII(byte), !decoder.hasPendingSequence {
                var end = index + 1
                while end < count, ParserByte.isPrintableASCII(buffer[end]) {
                    end += 1
                }
                flushPrintRun { target.apply($0) }
                target.printASCII(UnsafeBufferPointer(rebasing: buffer[index ..< end]))
                index = end
            } else {
                process(byte) { target.apply($0) }
                index += 1
            }
            if target.isWorkBudgetSpent {
                break
            }
        }
        flushPrintRun { target.apply($0) }
        return index
    }
}
