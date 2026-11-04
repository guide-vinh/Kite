import Foundation

/// CSI dispatch (TE-SEQ-03, -04, -08, -10 … -14). Anything not implemented here counts as unhandled.
extension TerminalScreen {
    mutating func dispatchCSI(_ sequence: CSISequence) {
        if sequence.privateMarker == nil, sequence.final == ScreenByte.decstrFinal,
           sequence.intermediates == [ScreenByte.decstrIntermediate]
        {
            softReset()
            return
        }
        guard sequence.intermediates.isEmpty else {
            unhandledSequenceCount += 1
            return
        }
        let handled = switch sequence.privateMarker {
        case nil:
            applyCursorCSI(sequence) ?? applyEditCSI(sequence) ?? applyStateCSI(sequence) ?? false
        case ScreenByte.decPrivateMarker:
            applyDECPrivateCSI(sequence)
        default:
            false
        }
        if !handled {
            unhandledSequenceCount += 1
        }
    }

    /// Cursor movement and CHT/CBT; `nil` when the final byte is none of them. CUP, HVP, VPA and VPR address rows
    /// from the origin (DECOM).
    private mutating func applyCursorCSI(_ sequence: CSISequence) -> Bool? {
        let count = sequence.count(at: 0)
        switch sequence.final {
        case ScreenByte.cuu: moveUp(count)
        case ScreenByte.cud: moveDown(count)
        case ScreenByte.cuf, ScreenByte.hpr: moveTo(row: cursor.row, column: cursor.column + count)
        case ScreenByte.cub: moveTo(row: cursor.row, column: cursor.column - count)
        case ScreenByte.cnl:
            moveDown(count)
            cursor.column = 0
        case ScreenByte.cpl:
            moveUp(count)
            cursor.column = 0
        case ScreenByte.cha, ScreenByte.hpa: moveTo(row: cursor.row, column: count - 1)
        case ScreenByte.vpa: moveTo(originRow: count - 1, column: cursor.column)
        case ScreenByte.vpr: moveTo(originRow: cursor.row - originTop + count, column: cursor.column)
        case ScreenByte.cup, ScreenByte.hvp: moveTo(originRow: count - 1, column: sequence.count(at: 1) - 1)
        case ScreenByte.cht: forwardTab(count)
        case ScreenByte.cbt: backwardTab(count)
        default: return nil
        }
        return true
    }

    /// Erase, insert, delete, scroll and REP; `nil` when the final byte is none of them.
    private mutating func applyEditCSI(_ sequence: CSISequence) -> Bool? {
        let count = sequence.count(at: 0)
        switch sequence.final {
        case ScreenByte.ed: return eraseInDisplay(sequence.selector)
        case ScreenByte.el: return eraseInLine(sequence.selector)
        case ScreenByte.ech: eraseCharacters(count)
        case ScreenByte.ich: insertCharacters(count)
        case ScreenByte.dch: deleteCharacters(count)
        case ScreenByte.il: insertLines(count)
        case ScreenByte.dl: deleteLines(count)
        case ScreenByte.su: scrollUp(count)
        case ScreenByte.sd:
            // With more than one parameter, `CSI … T` is xterm's highlight mouse tracking, not SD.
            guard sequence.parameters.count <= 1 else {
                return false
            }
            scrollDown(count)
        case ScreenByte.rep: repeatLastCharacter(count)
        default: return nil
        }
        return true
    }

    /// SGR, DECSTBM, SCOSC/SCORC (no parameters only: `CSI 1 u` is not SCORC), TBC and ANSI modes; `nil` when the
    /// final byte is none of them.
    private mutating func applyStateCSI(_ sequence: CSISequence) -> Bool? {
        switch sequence.final {
        case ScreenByte.sgr: selectGraphicRendition(sequence.parameters)
        case ScreenByte.decstbm: setScrollRegion(sequence)
        case ScreenByte.scosc where sequence.parameters.isEmpty: saveCursor()
        case ScreenByte.scorc where sequence.parameters.isEmpty: restoreCursor()
        case ScreenByte.tbc: return clearTabStops(sequence.selector)
        case ScreenByte.setMode: return setANSIModes(sequence, to: true)
        case ScreenByte.resetMode: return setANSIModes(sequence, to: false)
        default: return nil
        }
        return true
    }

    /// `CSI ? … h/l` (DECSET/DECRST) and `CSI ? J/K` (DECSED/DECSEL, treated as ED/EL: no protected cells).
    private mutating func applyDECPrivateCSI(_ sequence: CSISequence) -> Bool {
        switch sequence.final {
        case ScreenByte.ed: eraseInDisplay(sequence.selector)
        case ScreenByte.el: eraseInLine(sequence.selector)
        case ScreenByte.setMode: setDECModes(sequence, to: true)
        case ScreenByte.resetMode: setDECModes(sequence, to: false)
        default: false
        }
    }

    /// REP: repeats the last printed graphic character `count` times (capped at rows × columns), only right after
    /// a print run.
    private mutating func repeatLastCharacter(_ count: Int) {
        guard lastActionWasPrint, let scalar = lastPrintedScalar else {
            return
        }
        let width = max(UnicodeWidth.width(of: scalar), UnicodeWidth.narrow)
        for _ in 0 ..< min(count, rows * columns) {
            printGraphic(scalar, width: width)
        }
    }
}
