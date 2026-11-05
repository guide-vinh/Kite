@testable import TerminalCore

/// The invariants every parser input must keep (TE-PAR-08). Each check returns a description of the first
/// violation, or `nil`.
enum FuzzInvariants {
    /// Upper bound of `VTParser.bufferedByteCount`: a partial UTF-8 sequence (at most 3 bytes held), one private
    /// marker, `maxIntermediates` intermediates, `maxParameters` stored numbers and the larger string buffer. Not all
    /// of these can be held at once, so the real maximum is lower; the sum is a simple safe bound (4136 bytes).
    static let maxBufferedBytes = UTF8Byte.maxPendingBytes + 1 + TerminalLimits.maxIntermediates
        + TerminalLimits.maxParameters + max(TerminalLimits.maxOSCPayloadBytes, TerminalLimits.maxDCSPayloadBytes)

    private static let asciiSpace = UInt32(ParserByte.printableRange.lowerBound)
    private static let asciiDelete = UInt32(ParserByte.del)

    /// Feeds `input` split into two feeds at `splitOffset`, then checks every invariant.
    static func check(_ input: [UInt8], splitOffset: Int) -> String? {
        var parser = VTParser()
        var actions: [TerminalAction] = []
        parser.feed(input[..<splitOffset]) { actions.append($0) }
        if parser.bufferedByteCount > maxBufferedBytes {
            return "buffered \(parser.bufferedByteCount) bytes after the first feed"
        }
        parser.feed(input[splitOffset...]) { actions.append($0) }
        if parser.bufferedByteCount > maxBufferedBytes {
            return "buffered \(parser.bufferedByteCount) bytes after the second feed"
        }
        if let violation = actions.lazy.compactMap(violation(in:)).first {
            return violation
        }
        let unsplit = FixtureRunner.run(input, splits: []).actions
        if FixtureRunner.coalesced(actions) != unsplit {
            return "split at \(splitOffset) gives different actions"
        }
        _ = parser.feed([ParserByte.can])
        if !parser.isInGround {
            return "not in ground after CAN"
        }
        return nil
    }

    static func violation(in action: TerminalAction) -> String? {
        switch action {
        case let .printRun(scalars):
            printViolation(scalars)
        case let .execute(byte):
            ParserByte.isC0(byte) ? nil : "executed a non-C0 byte"
        case let .esc(sequence):
            sequence.intermediates.count > TerminalLimits.maxIntermediates ? "too many esc intermediates" : nil
        case let .csi(sequence):
            headerViolation(sequence.parameters, sequence.intermediates)
        case let .osc(string):
            string.payload.count > TerminalLimits.maxOSCPayloadBytes ? "OSC payload over limit" : nil
        case let .dcs(string):
            string.data.count > TerminalLimits.maxDCSPayloadBytes
                ? "DCS data over limit" : headerViolation(string.parameters, string.intermediates)
        }
    }

    private static func headerViolation(_ parameters: [CSIParameter], _ intermediates: [UInt8]) -> String? {
        let numbers = parameters.flatMap { [$0.value] + $0.subParameters }.compactMap(\.self)
        let numberCount = parameters.reduce(0) { $0 + 1 + $1.subParameters.count }
        if numberCount > TerminalLimits.maxParameters {
            return "\(numberCount) parameter numbers"
        }
        if numbers.contains(where: { $0 < 0 || $0 > TerminalLimits.maxParameterValue }) {
            return "parameter value out of range"
        }
        if intermediates.count > TerminalLimits.maxIntermediates {
            return "\(intermediates.count) intermediates"
        }
        return nil
    }

    /// C0, DEL and decoded C1 code points must never be printed. Bounds are hoisted into locals because this runs
    /// for every printed scalar of every fuzz input in a debug build.
    private static func printViolation(_ scalars: [Unicode.Scalar]) -> String? {
        let space = asciiSpace
        let delete = asciiDelete
        let c1First = ParserByte.c1ScalarRange.lowerBound
        let c1Last = ParserByte.c1ScalarRange.upperBound
        for scalar in scalars {
            let value = scalar.value
            if value < space || value == delete || (value >= c1First && value <= c1Last) {
                return "printed control scalar U+\(String(value, radix: 16))"
            }
        }
        return nil
    }
}
