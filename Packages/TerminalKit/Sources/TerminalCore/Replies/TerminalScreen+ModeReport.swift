import Foundation

/// DECRQM (`CSI Pa $ p`, `CSI ? Pd $ p`) answered with DECRPM (`CSI [?] Pa ; Ps $ y`), TE-SEQ-20, VT510 manual:
/// Ps 1 set, 2 reset, 0 not recognised. Only the first parameter is read; it goes back as decimal digits (a number
/// the parser already clamped), a missing one as 0.
///
/// Recognised: ANSI 4 (IRM) and 20 (LNM); DEC 1, 5, 6, 7, 12, 25, 47, 1047, 1048, 1049, 1000, 1002, 1003, 1004,
/// 1006, 1007, 2004, 2026, 2031. 47, 1047 and 1049 report the alternate screen being shown. 1048 only saves or restores
/// the cursor and holds no state, so it always reports reset. 9, 1005 and 1015 are ignored modes and report 0.
extension TerminalScreen {
    mutating func reportMode(_ sequence: CSISequence) -> SequenceOutcome {
        let mode = sequence.value(at: 0) ?? 0
        let state: Bool?
        switch sequence.privateMarker {
        case nil: state = ansiModeState(mode)
        case ScreenByte.decPrivateMarker: state = decModeState(mode) ?? inputModeState(mode)
        default: return .unhandled
        }
        let value = switch state {
        case true?: ReplyByte.modeSet
        case false?: ReplyByte.modeReset
        case nil: ReplyByte.modeNotRecognised
        }
        sendReply(TerminalReply.csi(
            marker: sequence.privateMarker == nil ? nil : ReplyByte.decPrivateMarker,
            [mode, value],
            intermediates: [ReplyByte.dollar],
            final: ReplyByte.modeReportFinal
        ))
        return .handled
    }

    private func ansiModeState(_ mode: Int) -> Bool? {
        switch mode {
        case ScreenByte.insertMode: modes.insert
        case ScreenByte.lineFeedNewLineMode: modes.lineFeedNewLine
        default: nil
        }
    }

    /// The T4 screen modes.
    private func decModeState(_ mode: Int) -> Bool? {
        switch mode {
        case ScreenByte.originMode: modes.originMode
        case ScreenByte.autowrapMode: modes.autowrap
        case ScreenByte.cursorVisibleMode: modes.cursorVisible
        case ScreenByte.alternateScreenMode, ScreenByte.alternateScreenClearMode,
             ScreenByte.alternateScreenSaveCursorMode: isAlternateScreenActive
        case ScreenByte.saveCursorMode: false
        default: nil
        }
    }

    /// The T7 input and reporting modes.
    private func inputModeState(_ mode: Int) -> Bool? {
        switch mode {
        case TerminalModeNumber.applicationCursorKeys: modes.applicationCursorKeys
        case TerminalModeNumber.reverseVideo: modes.reverseVideo
        case TerminalModeNumber.cursorBlink: cursorStyle.blinking
        case TerminalModeNumber.mouseNormal: modes.mouseTracking == .normal
        case TerminalModeNumber.mouseButtonEvent: modes.mouseTracking == .buttonEvent
        case TerminalModeNumber.mouseAnyEvent: modes.mouseTracking == .anyEvent
        case TerminalModeNumber.focusReporting: modes.focusReporting
        case TerminalModeNumber.mouseSGREncoding: modes.mouseEncoding == .sgr
        case TerminalModeNumber.alternateScroll: modes.alternateScroll
        case TerminalModeNumber.bracketedPaste: modes.bracketedPaste
        case TerminalModeNumber.synchronizedOutput: modes.synchronizedOutput
        case TerminalModeNumber.colorSchemeReporting: modes.colorSchemeReporting
        default: nil
        }
    }
}
