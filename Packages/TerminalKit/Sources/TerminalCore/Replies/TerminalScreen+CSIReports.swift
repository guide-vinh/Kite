import Foundation

/// CSI sequences with intermediates or the `>` `=` `<` markers, the device reports (TE-SEQ-20 … -27, xterm
/// `ctlseqs`), and the CSI sequences recognised and deliberately ignored (brief T7 "ignored-known"):
/// - `CSI = c` (DA3), DSR other than 5 / 6 / `? 6`, DA1/DA2 with another parameter;
/// - XTWINOPS `CSI … t` other than 22/23, so `CSI 20 t` / `CSI 21 t` (title reports) send nothing (TE-SEC-05);
///   22/23 are the title stack (`TerminalScreen+OSC`);
/// - xterm `modifyOtherKeys`: `CSI > Ps ; Ps m` (XTMODKEYS) and `CSI ? Ps m` (XTQMODKEYS);
/// - kitty keyboard protocol `CSI ? u`, `CSI > Ps u`, `CSI < Ps u`, `CSI = Ps ; Ps u` (no reply until Q4);
/// - `CSI Ps % m`: one of the two probes vim sends between a cursor move and a `CSI 6 n` at startup to see whether
///   the terminal swallows sequences it does not know (vim `:help terminalprops()`: "Vim will detect the working
///   of sending t_RS and t_RC on startup"). It has no meaning to implement; swallowing it is the expected answer.
extension TerminalScreen {
    /// DA1, DSR and XTWINOPS without marker or intermediates; `nil` for any other final.
    mutating func applyReportCSI(_ sequence: CSISequence) -> SequenceOutcome? {
        let selector = sequence.value(at: 0) ?? 0
        switch sequence.final {
        case ScreenByte.deviceAttributes:
            guard selector == 0 else {
                return .ignored
            }
            sendReply(TerminalReply.csi(
                marker: ReplyByte.decPrivateMarker,
                ReplyByte.primaryAttributes,
                final: ReplyByte.deviceAttributesFinal
            ))
        case ScreenByte.dsr where selector == ScreenByte.dsrStatus:
            sendReply(TerminalReply.csi([ReplyByte.statusOK], final: ReplyByte.statusFinal))
        case ScreenByte.dsr where selector == ScreenByte.dsrCursorPosition:
            sendReply(TerminalReply.csi(cursorReportParameters, final: ReplyByte.cursorPositionFinal))
        case ScreenByte.dsr:
            return .ignored
        case ScreenByte.windowOperations:
            let isTitleStack = selector == ScreenByte.titlePush || selector == ScreenByte.titlePop
            return isTitleStack ? applyTitleStack(sequence) : .ignored
        default:
            return nil
        }
        return .handled
    }

    /// `CSI ? 6 n` (DECXCPR) answers `CSI ? row ; column R`, `CSI ? 996 n` the colour scheme
    /// (`TerminalScreen+ColorScheme`); any other `CSI ? Ps n` is ignored.
    mutating func reportDECStatus(_ sequence: CSISequence) -> SequenceOutcome {
        switch sequence.value(at: 0) {
        case ScreenByte.dsrCursorPosition:
            sendReply(TerminalReply.csi(
                marker: ReplyByte.decPrivateMarker,
                cursorReportParameters,
                final: ReplyByte.cursorPositionFinal
            ))
        case ScreenByte.dsrColorScheme:
            reportColorScheme()
        default:
            return .ignored
        }
        return .handled
    }

    /// CSI with the `>`, `=` or `<` marker and no intermediates.
    mutating func applyMarkedCSI(_ sequence: CSISequence) -> SequenceOutcome {
        let isDefaultSelector = (sequence.value(at: 0) ?? 0) == 0
        switch (sequence.privateMarker, sequence.final) {
        case (ScreenByte.secondaryMarker, ScreenByte.deviceAttributes):
            guard isDefaultSelector else {
                return .ignored
            }
            sendReply(TerminalReply.csi(
                marker: ReplyByte.secondaryMarker,
                ReplyByte.secondaryAttributes,
                final: ReplyByte.deviceAttributesFinal
            ))
            return .handled
        case (ScreenByte.secondaryMarker, ScreenByte.cursorStyleFinal):
            return isDefaultSelector ? reportVersion() : .ignored
        case (ScreenByte.secondaryMarker, ScreenByte.sgr), (ScreenByte.secondaryMarker, ScreenByte.kittyKeyboardFinal),
             (ScreenByte.tertiaryMarker, ScreenByte.deviceAttributes),
             (ScreenByte.tertiaryMarker, ScreenByte.kittyKeyboardFinal),
             (ScreenByte.lessThanMarker, ScreenByte.kittyKeyboardFinal):
            return .ignored
        default:
            return .unhandled
        }
    }

    /// CSI with exactly one intermediate: DECSTR `CSI ! p`, DECSCUSR `CSI Ps SP q`, DECRQM `CSI [?] Ps $ p`, and
    /// vim's `CSI Ps % m` probe (ignored).
    mutating func applyIntermediateCSI(_ sequence: CSISequence) -> SequenceOutcome {
        guard sequence.intermediates.count == 1 else {
            return .unhandled
        }
        let isPlain = sequence.privateMarker == nil
        switch (sequence.intermediates[0], sequence.final) {
        case (ScreenByte.decstrIntermediate, ScreenByte.decstrFinal) where isPlain:
            softReset()
            return .handled
        case (ScreenByte.cursorStyleIntermediate, ScreenByte.cursorStyleFinal) where isPlain:
            return setCursorStyle(sequence.value(at: 0) ?? 0)
        case (ScreenByte.modeRequestIntermediate, ScreenByte.modeRequestFinal):
            return reportMode(sequence)
        case (ScreenByte.percentIntermediate, ScreenByte.sgr) where isPlain:
            return .ignored
        default:
            return .unhandled
        }
    }

    /// The cursor as `[row, column]`, 1-based; the row counts from the top margin under DECOM. With a pending wrap
    /// the cursor is on the last column, which is what is reported (xterm).
    private var cursorReportParameters: [Int] {
        [max(cursor.row - originTop, 0) + 1, cursor.column + 1]
    }

    /// XTVERSION: `DCS > | name version ST` from the configured identity (already filtered); no reply without one.
    private mutating func reportVersion() -> SequenceOutcome {
        guard let identity = host.configuration.identity else {
            return .handled
        }
        var body = [ReplyByte.secondaryMarker, ReplyByte.pipe] + Array(identity.name.utf8)
        if !identity.version.isEmpty {
            body += [ReplyByte.space] + Array(identity.version.utf8)
        }
        sendReply(TerminalReply.dcs(body))
        return .handled
    }
}
