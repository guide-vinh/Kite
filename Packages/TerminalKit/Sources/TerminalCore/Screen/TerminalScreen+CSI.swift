import Foundation

/// CSI dispatch (TE-SEQ-08, -10, -13, -14 for round A). Anything not implemented here counts as unhandled.
extension TerminalScreen {
    mutating func dispatchCSI(_ sequence: CSISequence) {
        guard sequence.intermediates.isEmpty else {
            unhandledSequenceCount += 1
            return
        }
        let handled = switch sequence.privateMarker {
        case nil:
            applyCursorCSI(sequence) ?? applyEditCSI(sequence) ?? false
        case ScreenByte.decPrivateMarker:
            applyDECPrivateCSI(sequence)
        default:
            false
        }
        if !handled {
            unhandledSequenceCount += 1
        }
    }

    /// Cursor movement; `nil` when the final byte is not a cursor movement.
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
        case ScreenByte.vpa: moveTo(row: count - 1, column: cursor.column)
        case ScreenByte.vpr: moveTo(row: cursor.row + count, column: cursor.column)
        case ScreenByte.cup, ScreenByte.hvp: moveTo(row: count - 1, column: sequence.count(at: 1) - 1)
        default: return nil
        }
        return true
    }

    /// Erase, insert, delete, scroll, REP and ANSI modes; `nil` when the final byte is none of them.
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

    // MARK: Modes

    /// SM/RM: IRM (4) and LNM (20). Returns false when any parameter names another mode.
    private mutating func setANSIModes(_ sequence: CSISequence, to isSet: Bool) -> Bool {
        var allHandled = !sequence.parameters.isEmpty
        for parameter in sequence.parameters {
            switch parameter.value {
            case ScreenByte.insertMode: modes.insert = isSet
            case ScreenByte.lineFeedNewLineMode: modes.lineFeedNewLine = isSet
            default: allHandled = false
            }
        }
        return allHandled
    }

    /// DECSET/DECRST: DECAWM (7) and DECTCEM (25). Returns false when any parameter names another mode.
    private mutating func setDECModes(_ sequence: CSISequence, to isSet: Bool) -> Bool {
        var allHandled = !sequence.parameters.isEmpty
        for parameter in sequence.parameters {
            switch parameter.value {
            case ScreenByte.autowrapMode:
                modes.autowrap = isSet
                isWrapPending = false
            case ScreenByte.cursorVisibleMode:
                modes.cursorVisible = isSet
            default:
                allHandled = false
            }
        }
        return allHandled
    }
}
