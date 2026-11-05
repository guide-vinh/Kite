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
        guard !collector.isOverLimit else {
            enterGround()
            return
        }
        let csi = CSISequence(
            privateMarker: collector.privateMarker,
            parameters: collector.parameters,
            intermediates: collector.intermediates,
            final: final
        )
        // Emitted before the collector is cleared: once the action is gone the collector's buffers are unique again
        // and `clear()` keeps them for the next sequence. The sink never sees the parser's state.
        emit(.csi(csi), sink)
        enterGround()
    }
}
