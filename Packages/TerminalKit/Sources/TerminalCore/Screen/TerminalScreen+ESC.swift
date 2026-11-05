import Foundation

/// ESC dispatch (TE-SEQ-02 … -07): IND, NEL, RI, HTS, DECSC, DECRC, RIS, DECKPAM/DECKPNM, DECALN and the G0/G1
/// designations. Anything else counts as unhandled.
extension TerminalScreen {
    mutating func dispatchESC(_ sequence: EscSequence) {
        var handled = false
        switch sequence.intermediates.first {
        case nil:
            handled = applyPlainESC(sequence.final)
        case ScreenByte.designateG0, ScreenByte.designateG1:
            handled = designateCharset(sequence)
        case ScreenByte.decalnIntermediate where sequence.intermediates.count == 1
            && sequence.final == ScreenByte.decalnFinal:
            screenAlignmentTest()
            handled = true
        default:
            break
        }
        if !handled {
            unhandledSequenceCount += 1
        }
    }

    /// ESC without intermediates. Returns false for a final this model does not implement.
    private mutating func applyPlainESC(_ final: UInt8) -> Bool {
        switch final {
        case ScreenByte.ind:
            isWrapPending = false
            index()
        case ScreenByte.nel:
            isWrapPending = false
            index()
            cursor.column = 0
        case ScreenByte.ri:
            isWrapPending = false
            reverseIndex()
        case ScreenByte.hts:
            tabStops[cursor.column] = true
        case ScreenByte.decsc:
            saveCursor()
        case ScreenByte.decrc:
            restoreCursor()
        case ScreenByte.ris:
            fullReset()
        case ScreenByte.deckpam, ScreenByte.deckpnm:
            modes.applicationKeypad = final == ScreenByte.deckpam
        default:
            return false
        }
        return true
    }

    /// `ESC ( F` / `ESC ) F`: designates ASCII (`B`) or DEC Special Graphics (`0`) into G0 / G1. Any other
    /// designation (another final, or more intermediates) designates ASCII and returns false, so it is counted.
    private mutating func designateCharset(_ sequence: EscSequence) -> Bool {
        let isKnown = sequence.intermediates.count == 1
            && (sequence.final == TerminalCharsets.asciiDesignator
                || sequence.final == TerminalCharsets.specialGraphicsDesignator)
        let designator = isKnown ? sequence.final : TerminalCharsets.asciiDesignator
        if sequence.intermediates.first == ScreenByte.designateG0 {
            charsets.g0Designator = designator
        } else {
            charsets.g1Designator = designator
        }
        return isKnown
    }
}
