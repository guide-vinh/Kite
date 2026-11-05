import Foundation

/// The fixed bytes and numbers replies are built from (xterm `ctlseqs`, DEC VT510 manual). Replies use the 7-bit
/// forms only (`ESC [`, `ESC P`, `ESC \`). A reply holds these bytes, decimal digits of numbers from our own state,
/// and the filtered `TerminalIdentity`; never bytes a program sent (ADR 0031 D9, TE-SEC-05).
enum ReplyByte {
    static let esc: UInt8 = 0x1B
    static let csiIntroducer = UInt8(ascii: "[")
    static let dcsIntroducer = UInt8(ascii: "P")
    /// `ESC \` (ST) ends a DCS reply.
    static let stringTerminatorFinal = UInt8(ascii: "\\")
    static let separator = UInt8(ascii: ";")
    static let subSeparator = UInt8(ascii: ":")
    static let space = UInt8(ascii: " ")
    static let decPrivateMarker = UInt8(ascii: "?")
    static let secondaryMarker = UInt8(ascii: ">")
    static let dollar = UInt8(ascii: "$")
    static let plus = UInt8(ascii: "+")
    static let pipe = UInt8(ascii: "|")

    // MARK: Finals

    /// DA1 / DA2 reply final.
    static let deviceAttributesFinal = UInt8(ascii: "c")
    /// DSR 5 reply final.
    static let statusFinal = UInt8(ascii: "n")
    /// CPR / DECXCPR reply final.
    static let cursorPositionFinal = UInt8(ascii: "R")
    /// DECRPM (`CSI … $ y`) final.
    static let modeReportFinal = UInt8(ascii: "y")
    /// DECRPSS (`DCS Ps $ r … ST`) and XTGETTCAP (`DCS 0 + r ST`) final.
    static let settingReportFinal = UInt8(ascii: "r")

    // MARK: Numbers

    /// DA1: VT220-class (62) with ANSI colour (22), TE-SEQ-23.
    static let primaryAttributes = [62, 22]
    /// DA2: terminal type 1 (VT220), firmware 277, ROM 0. vim's `'ttymouse'` help: an xterm version of 277 or
    /// higher selects SGR mouse reports, which we implement (mode 1006).
    static let secondaryAttributes = [1, 277, 0]
    /// DSR 5 answer: "ready, no malfunction".
    static let statusOK = 0
    /// DECRPM states (VT510 manual DECRQM): 0 not recognised, 1 set, 2 reset.
    static let modeNotRecognised = 0
    static let modeSet = 1
    static let modeReset = 2
    /// DECRPSS validity as the brief and `ctlseqs` give it: 1 valid request, 0 invalid.
    static let settingValid = 1
    static let settingInvalid = 0
    /// XTGETTCAP: 0, the capability is not available.
    static let capabilityNotAvailable = 0
}
