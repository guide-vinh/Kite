import Foundation

/// SM/RM (ANSI modes) and DECSET/DECRST (DEC private modes), TE-SEQ-13 and -14. A sequence with any mode this model
/// does not implement counts as unhandled once; its implemented modes are still applied, in order.
extension TerminalScreen {
    /// SM/RM: IRM (4) and LNM (20). Returns false when any parameter names another mode.
    mutating func setANSIModes(_ sequence: CSISequence, to isSet: Bool) -> Bool {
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

    /// DECSET/DECRST. Returns false when any parameter names a mode this model does not implement.
    mutating func setDECModes(_ sequence: CSISequence, to isSet: Bool) -> Bool {
        var allHandled = !sequence.parameters.isEmpty
        for parameter in sequence.parameters where !setDECMode(parameter.value, to: isSet) {
            allHandled = false
        }
        return allHandled
    }

    /// One DEC private mode: DECOM (6), DECAWM (7), DECTCEM (25), and the alternate screen modes 47, 1047, 1048 and
    /// 1049. Returns false for any other mode.
    private mutating func setDECMode(_ mode: Int?, to isSet: Bool) -> Bool {
        switch mode {
        case ScreenByte.originMode:
            setOriginMode(isSet)
        case ScreenByte.autowrapMode:
            modes.autowrap = isSet
            isWrapPending = false
        case ScreenByte.cursorVisibleMode:
            modes.cursorVisible = isSet
        case ScreenByte.alternateScreenMode:
            switchScreen(toAlternate: isSet)
        case ScreenByte.alternateScreenClearMode:
            setAlternateScreenClearMode(isSet)
        case ScreenByte.saveCursorMode:
            if isSet {
                saveCursor()
            } else {
                restoreCursor()
            }
        case ScreenByte.alternateScreenSaveCursorMode:
            setAlternateScreenSaveCursorMode(isSet)
        default:
            return false
        }
        return true
    }
}
