import Foundation

/// The printable-ASCII fast path (round B1 of brief T17): in the ground state with no partial UTF-8 character, a run
/// of printable ASCII bytes goes to the target in one call, as a slice of the input, instead of one scalar at a time
/// through `pendingPrintRun` and a `.printRun` action.
extension VTParser {
    /// Parses `buffer` like `feed(_:into:)`, delivering actions to `target.apply(_:)` and printable-ASCII runs to
    /// `target.printASCII(_:)`. Scalars already pending are handed over first, so the target sees the same print
    /// sequence in the same order. Every index stays below `buffer.count`. A complete UTF-8 character in the ground
    /// state joins the print run in one step (`VTParser+UTF8`).
    ///
    /// Stops early, after at least one byte, once `target.isWorkBudgetSpent`; returns how many bytes it parsed. The
    /// caller feeds the rest later: a stop is the same as a split of the input there.
    @discardableResult
    mutating func feed(_ buffer: UnsafeBufferPointer<UInt8>, into target: inout some VTParserTarget) -> Int {
        let count = buffer.count
        // The printable range in locals, and `if case` for the state: in debug builds a static constant, the
        // predicate and the derived `==` are each a call per byte (RESTOREPERF).
        let printableFirst = ParserByte.printableFirst
        let del = ParserByte.del
        let firstNonASCII = UTF8Byte.firstNonASCII
        var index = 0
        while index < count {
            let byte = buffer[index]
            if case .ground = state, byte >= printableFirst, byte < del, !decoder.hasPendingSequence {
                var end = index + 1
                while end < count, buffer[end] >= printableFirst, buffer[end] < del {
                    end += 1
                }
                if !pendingPrintRun.isEmpty {
                    flushPrintRun { target.apply($0) }
                }
                target.printASCII(UnsafeBufferPointer(rebasing: buffer[index ..< end]))
                index = end
            } else if byte >= firstNonASCII, case .ground = state, !decoder.hasPendingSequence,
                      let character = Self.wholeCharacter(in: buffer, at: index)
            {
                pendingPrintRun.append(character.scalar)
                index += character.length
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
