import Foundation

/// CSI dispatch (TE-SEQ-03, -04, -08, -10 … -14, -20 … -27). Sequences with intermediates, with the `>` `<` `=`
/// markers and the reports are in `TerminalScreen+CSIReports`. Anything not recognised counts as unhandled.
extension TerminalScreen {
    mutating func dispatchCSI(_ sequence: CSISequence) {
        let outcome: SequenceOutcome = if !sequence.intermediates.isEmpty {
            applyIntermediateCSI(sequence)
        } else {
            switch sequence.privateMarker {
            case nil: applyPlainCSI(sequence)
            case ScreenByte.decPrivateMarker: applyDECPrivateCSI(sequence)
            default: applyMarkedCSI(sequence)
            }
        }
        record(outcome)
    }

    /// CSI without a marker or intermediates: reports and ignored XTWINOPS first, then the screen operations.
    private mutating func applyPlainCSI(_ sequence: CSISequence) -> SequenceOutcome {
        if let outcome = applyReportCSI(sequence) {
            return outcome
        }
        let handled = applyCursorCSI(sequence) ?? applyEditCSI(sequence) ?? applyStateCSI(sequence) ?? false
        return SequenceOutcome(handled: handled)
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

    /// `CSI ? … h/l` (DECSET/DECRST), `CSI ? J/K` (DECSED/DECSEL, treated as ED/EL: no protected cells), `CSI ? 6 n`
    /// (DECXCPR), and the ignored `CSI ? Ps m` (XTQMODKEYS) and `CSI ? u` (kitty keyboard query, Q4).
    private mutating func applyDECPrivateCSI(_ sequence: CSISequence) -> SequenceOutcome {
        switch sequence.final {
        case ScreenByte.ed: SequenceOutcome(handled: eraseInDisplay(sequence.selector))
        case ScreenByte.el: SequenceOutcome(handled: eraseInLine(sequence.selector))
        case ScreenByte.setMode: setDECModes(sequence, to: true)
        case ScreenByte.resetMode: setDECModes(sequence, to: false)
        case ScreenByte.dsr: reportDECStatus(sequence)
        case ScreenByte.sgr, ScreenByte.kittyKeyboardFinal: .ignored
        default: .unhandled
        }
    }

    /// REP: repeats the last printed graphic character `count` times, only right after a print run. The count is
    /// capped at `TerminalLimits.maxRepeatCount`, and the repeat stops once it did
    /// `TerminalLimits.maxRepeatWorkScreens` screens of work (reached only in insert mode, where every character
    /// shifts the rest of its row).
    private mutating func repeatLastCharacter(_ count: Int) {
        guard lastActionWasPrint, let scalar = lastPrintedScalar else {
            return
        }
        let width = max(UnicodeWidth.width(of: scalar), UnicodeWidth.narrow)
        let workCap = TerminalLimits.maxRepeatWorkScreens * columns * rows
        let workBefore = workDone
        for _ in 0 ..< min(count, TerminalLimits.maxRepeatCount(columns: columns, rows: rows)) {
            guard workDone - workBefore < workCap else {
                return
            }
            printGraphic(scalar, width: width)
        }
    }
}
