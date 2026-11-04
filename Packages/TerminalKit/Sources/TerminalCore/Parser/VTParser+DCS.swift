import Foundation

extension VTParser {
    /// DCS entry, param and intermediate: the CSI-like header before the data (TE-PAR-01).
    mutating func processDCSHeader(_ byte: UInt8, _ sink: ActionSink) {
        switch byte {
        case ParserByte.c0Range:
            execute(byte, sink)
        case ParserByte.del:
            break
        case ParserByte.csiFinalRange:
            // An over-limit header still collects to ST and is dropped there (TE-PAR-07).
            collector.finishParameters()
            clearStringBuffer()
            dcsFinal = byte
            state = .dcsPassthrough
        case ParserByte.highBitRange:
            // Not part of the header grammar: the whole string is ignored up to its end.
            state = .dcsIgnore
        default:
            state = .dcs(collector.collectHeaderByte(byte, in: state.headerPhase))
        }
    }

    /// DCS passthrough: every byte except DEL is data, up to ST, CAN or SUB.
    mutating func processDCSData(_ byte: UInt8) {
        guard byte != ParserByte.del else {
            return
        }
        bufferStringByte(byte, limit: TerminalLimits.maxDCSPayloadBytes)
    }

    /// Dispatches the DCS at its ST, unless its header or data exceeded a limit.
    mutating func dispatchDCS(_ sink: ActionSink) {
        let sequence = collector
        let data = stringBuffer
        let isOverLimit = sequence.isOverLimit || stringIsOverLimit
        let final = dcsFinal
        enterGround()
        guard !isOverLimit, let final else {
            return
        }
        let dcs = DCSString(
            privateMarker: sequence.privateMarker,
            parameters: sequence.parameters,
            intermediates: sequence.intermediates,
            final: final,
            data: data
        )
        emit(.dcs(dcs), sink)
    }
}
