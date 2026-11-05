import Foundation

/// DCS dispatch (TE-SEQ-35, -36, ADR 0031 D5): DECRQSS (`DCS $ q Pt ST`) for `m`, `r` and `SP q`, and XTGETTCAP
/// (`DCS + q … ST`). Every other DCS (sixel, tmux passthrough, vim's `DCS z z ST` probe, …) is ignored: counted, no
/// reply, no state change. No reply ever holds the request's data.
extension TerminalScreen {
    private static let requestStatusIntermediate = UInt8(ascii: "$")
    private static let termcapIntermediate = UInt8(ascii: "+")
    private static let requestFinal = UInt8(ascii: "q")
    /// DECRQSS settings: SGR `m`, DECSTBM `r`, DECSCUSR `SP q`.
    private static let sgrSetting: [UInt8] = [UInt8(ascii: "m")]
    private static let marginsSetting: [UInt8] = [UInt8(ascii: "r")]
    private static let cursorStyleSetting: [UInt8] = [UInt8(ascii: " "), UInt8(ascii: "q")]

    mutating func dispatchDCS(_ string: DCSString) -> SequenceOutcome {
        guard string.privateMarker == nil, string.final == Self.requestFinal, string.intermediates.count == 1 else {
            return .ignored
        }
        switch string.intermediates[0] {
        case Self.requestStatusIntermediate:
            sendReply(TerminalReply.dcs(settingReport(for: string.data)))
        case Self.termcapIntermediate:
            sendReply(TerminalReply.dcs(
                TerminalReply.decimal(ReplyByte.capabilityNotAvailable) +
                    [ReplyByte.plus, ReplyByte.settingReportFinal]
            ))
        default:
            return .ignored
        }
        return .handled
    }

    /// The DECRPSS body: `1 $ r <setting>` for a known request, else `0 $ r` (the request is never echoed).
    private func settingReport(for request: [UInt8]) -> [UInt8] {
        let setting: [UInt8]
        switch request {
        case Self.sgrSetting:
            setting = currentStyle.sgrReport + Self.sgrSetting
        case Self.marginsSetting:
            setting = TerminalReply.joined([scrollTop + 1, scrollBottom + 1]) + Self.marginsSetting
        case Self.cursorStyleSetting:
            setting = TerminalReply.decimal(cursorStyle.decscusrNumber) + Self.cursorStyleSetting
        default:
            return TerminalReply.decimal(ReplyByte.settingInvalid) + [ReplyByte.dollar, ReplyByte.settingReportFinal]
        }
        return TerminalReply.decimal(ReplyByte.settingValid) + [ReplyByte.dollar, ReplyByte.settingReportFinal] +
            setting
    }
}
