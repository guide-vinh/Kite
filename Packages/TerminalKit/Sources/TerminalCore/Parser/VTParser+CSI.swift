import Foundation

extension VTParser {
    /// CSI entry, param, intermediate and ignore (TE-PAR-01, TE-PAR-06, TE-PAR-07).
    mutating func processCSI(_ byte: UInt8, _ sink: ActionSink) {
        switch byte {
        case ParserByte.c0Range:
            execute(byte, sink)
        case ParserByte.del:
            break
        case ParserByte.csiFinalRange:
            if state == .csiIgnore {
                enterGround()
            } else {
                dispatchCSI(final: byte, sink)
            }
        case ParserByte.highBitRange:
            // Not part of the CSI grammar: the sequence is invalid and ignored up to its final byte.
            state = .csiIgnore
        default:
            state = .csi(collector.collectHeaderByte(byte, in: state.headerPhase))
        }
    }

    private mutating func dispatchCSI(final: UInt8, _ sink: ActionSink) {
        collector.finishParameters()
        let sequence = collector
        enterGround()
        guard !sequence.isOverLimit else {
            return
        }
        let csi = CSISequence(
            privateMarker: sequence.privateMarker,
            parameters: sequence.parameters,
            intermediates: sequence.intermediates,
            final: final
        )
        emit(.csi(csi), sink)
    }
}
