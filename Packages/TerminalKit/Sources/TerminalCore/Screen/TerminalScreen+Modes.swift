import Foundation

/// SM/RM (ANSI modes) and DECSET/DECRST (DEC private modes), TE-SEQ-13 … -19. A sequence with any mode this model
/// does not recognise counts as unhandled once; else one with an ignored mode (9, 1005, 1015) counts as ignored
/// once. Its implemented modes are still applied, in order.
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

    /// DECSET/DECRST of every parameter, in order.
    mutating func setDECModes(_ sequence: CSISequence, to isSet: Bool) -> SequenceOutcome {
        guard !sequence.parameters.isEmpty else {
            return .unhandled
        }
        var outcome = SequenceOutcome.handled
        for parameter in sequence.parameters {
            switch setDECMode(parameter.value, to: isSet) {
            case .handled: break
            case .ignored where outcome == .handled: outcome = .ignored
            case .ignored: break
            case .unhandled: outcome = .unhandled
            }
        }
        return outcome
    }

    /// One DEC private mode: the screen modes here, the input and reporting modes in `setInputMode`.
    private mutating func setDECMode(_ mode: Int?, to isSet: Bool) -> SequenceOutcome {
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
            return setInputMode(mode, to: isSet)
        }
        return .handled
    }

    /// DECCKM (1), DECSCNM (5), cursor blink (12), mouse (1000, 1002, 1003, 1006), focus (1004), alternate scroll
    /// (1007), bracketed paste (2004), synchronized output (2026), colour-scheme reports (2031); 9, 1005 and 1015 are
    /// ignored. Setting 2031 sends nothing; only a later flip of the scheme does (`TerminalScreen+ColorScheme`).
    private mutating func setInputMode(_ mode: Int?, to isSet: Bool) -> SequenceOutcome {
        switch mode {
        case TerminalModeNumber.applicationCursorKeys: modes.applicationCursorKeys = isSet
        case TerminalModeNumber.reverseVideo: setReverseVideo(isSet)
        case TerminalModeNumber.cursorBlink: cursorStyle.blinking = isSet
        case TerminalModeNumber.mouseNormal: setMouseTracking(.normal, isSet)
        case TerminalModeNumber.mouseButtonEvent: setMouseTracking(.buttonEvent, isSet)
        case TerminalModeNumber.mouseAnyEvent: setMouseTracking(.anyEvent, isSet)
        case TerminalModeNumber.mouseSGREncoding: modes.mouseEncoding = isSet ? .sgr : .legacy
        case TerminalModeNumber.focusReporting: modes.focusReporting = isSet
        case TerminalModeNumber.alternateScroll: modes.alternateScroll = isSet
        case TerminalModeNumber.bracketedPaste: modes.bracketedPaste = isSet
        case TerminalModeNumber.synchronizedOutput: modes.synchronizedOutput = isSet
        case TerminalModeNumber.colorSchemeReporting: modes.colorSchemeReporting = isSet
        case let mode? where TerminalModeNumber.ignoredDECModes.contains(mode): return .ignored
        default: return .unhandled
        }
        return .handled
    }

    /// Setting selects `tracking`; resetting turns tracking off only when `tracking` is the active one.
    private mutating func setMouseTracking(_ tracking: MouseTrackingMode, _ isSet: Bool) {
        if isSet {
            modes.mouseTracking = tracking
        } else if modes.mouseTracking == tracking {
            modes.mouseTracking = .off
        }
    }

    /// DECSCNM changes how every cell is drawn, so a change needs a full redraw.
    private mutating func setReverseVideo(_ isSet: Bool) {
        guard modes.reverseVideo != isSet else {
            return
        }
        modes.reverseVideo = isSet
        needsFullRedraw = true
    }
}
