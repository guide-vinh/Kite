import Foundation

extension VTParser {
    /// Ground: C0 is executed, ESC starts a sequence, DEL is ignored, everything else goes through the UTF-8
    /// decoder (TE-PAR-02, TE-PAR-03, TE-PAR-05).
    mutating func processGround(_ byte: UInt8, _ sink: ActionSink) {
        if ParserByte.isPrintableASCII(byte), !decoder.hasPendingSequence {
            // Fast path for plain text; the decoder would return the same scalar.
            pendingPrintRun.append(Unicode.Scalar(byte))
            return
        }
        if ParserByte.isC0(byte) || byte == ParserByte.del {
            // A control byte ends a partial UTF-8 sequence with one U+FFFD and is then handled normally.
            if decoder.finishPendingSequence() {
                pendingPrintRun.append(UTF8Byte.replacement)
            }
            processGroundControl(byte, sink)
            return
        }
        let result = decoder.decode(byte)
        var replacements = result.replacementCount
        while replacements > 0 {
            pendingPrintRun.append(UTF8Byte.replacement)
            replacements -= 1
        }
        // Decoded C1 code points are dropped, never executed or printed (ADR 0031 D3).
        if let scalar = result.scalar, !ParserByte.isC1Scalar(scalar.value) {
            pendingPrintRun.append(scalar)
        }
    }

    private mutating func processGroundControl(_ byte: UInt8, _ sink: ActionSink) {
        switch byte {
        case ParserByte.esc:
            enterEscape()
        case ParserByte.del:
            break
        default:
            // Includes CAN and SUB, which have nothing to abort in ground.
            execute(byte, sink)
        }
    }
}
