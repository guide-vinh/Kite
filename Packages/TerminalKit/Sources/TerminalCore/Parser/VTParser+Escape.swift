import Foundation

extension VTParser {
    /// Escape: the byte after ESC selects a 7-bit C1 form, collects an intermediate or dispatches (TE-PAR-05).
    mutating func processEscape(_ byte: UInt8, _ sink: ActionSink) {
        switch byte {
        case ParserByte.c0Range:
            execute(byte, sink)
        case ParserByte.del:
            break
        case ParserByte.intermediateRange:
            collector.collectIntermediate(byte)
            state = .escapeIntermediate
        case ParserByte.csiFinal:
            state = .csiEntry
        case ParserByte.oscFinal:
            state = .oscString
        case ParserByte.dcsFinal:
            state = .dcsEntry
        case ParserByte.sosFinal, ParserByte.pmFinal, ParserByte.apcFinal:
            state = .sosPmApcString
        case ParserByte.stFinal:
            // A lone ST outside a string ends nothing and produces no action.
            enterGround()
        case ParserByte.escFinalRange:
            dispatchEsc(final: byte, sink)
        default:
            reprocessInGround(byte, sink)
        }
    }

    /// Escape intermediate: more intermediates, then any final byte dispatches as `.esc`.
    mutating func processEscapeIntermediate(_ byte: UInt8, _ sink: ActionSink) {
        switch byte {
        case ParserByte.c0Range:
            execute(byte, sink)
        case ParserByte.del:
            break
        case ParserByte.intermediateRange:
            collector.collectIntermediate(byte)
        case ParserByte.escFinalRange:
            dispatchEsc(final: byte, sink)
        default:
            reprocessInGround(byte, sink)
        }
    }

    /// A byte 0x80–0xFF makes the escape sequence invalid: drop it and decode the byte as text.
    private mutating func reprocessInGround(_ byte: UInt8, _ sink: ActionSink) {
        enterGround()
        processGround(byte, sink)
    }

    private mutating func dispatchEsc(final: UInt8, _ sink: ActionSink) {
        let sequence = collector
        enterGround()
        guard !sequence.isOverLimit else {
            return
        }
        emit(.esc(EscSequence(intermediates: sequence.intermediates, final: final)), sink)
    }
}
