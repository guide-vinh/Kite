import Foundation

extension VTParser {
    /// OSC string, DCS passthrough, DCS ignore and SOS/PM/APC string. ESC, CAN and SUB were already handled by
    /// the "anywhere" transitions; inside strings C0 is never executed (TE-PAR-04).
    mutating func processString(_ byte: UInt8, _ sink: ActionSink) {
        switch state {
        case .oscString:
            processOSC(byte, sink)
        case .dcsPassthrough:
            processDCSData(byte)
        default:
            // DCS ignore and SOS/PM/APC: the contents are dropped.
            break
        }
    }

    /// The byte after an ESC inside a string: `\` completes ST and ends the string; anything else drops the
    /// string and is handled in the escape state.
    mutating func processStringEscape(_ byte: UInt8, _ sink: ActionSink) {
        guard byte == ParserByte.stFinal else {
            enterEscape()
            processEscape(byte, sink)
            return
        }
        switch state {
        case .oscStringEscape:
            dispatchOSC(terminator: .st, sink)
        case .dcsPassthroughEscape:
            dispatchDCS(sink)
        default:
            enterGround()
        }
    }

    private mutating func processOSC(_ byte: UInt8, _ sink: ActionSink) {
        switch byte {
        case ParserByte.bel:
            dispatchOSC(terminator: .bel, sink)
        case ParserByte.c0Range, ParserByte.del:
            break
        default:
            // Printable ASCII and raw UTF-8 bytes; decoding the payload is the interpreter's job.
            bufferStringByte(byte, limit: TerminalLimits.maxOSCPayloadBytes)
        }
    }

    private mutating func dispatchOSC(terminator: StringTerminator, _ sink: ActionSink) {
        let payload = stringBuffer
        let isOverLimit = stringIsOverLimit
        enterGround()
        guard !isOverLimit else {
            return
        }
        emit(.osc(OSCString(payload: payload, terminator: terminator)), sink)
    }
}
