@testable import TerminalCore

/// T7 fuzz invariants (brief T7 round A, spec "Test strategy" D): each take of replies fits the cap, never holds the
/// marker the generator puts in OSC/DCS payloads, and uses only the bytes our fixed replies are built from (the fuzz
/// emulator has no identity, so no name or version); the cursor style is always one DECSCUSR can select.
extension ScreenFuzzInvariants {
    /// Every byte a reply may hold without an identity: ESC, the introducers and finals of our replies, the digits
    /// and separators of numbers, and (round B) the OSC colour reports: `]`, BEL, `rgb:`, `/` and lower-case hex.
    static let replyAlphabet = Set(Array("\u{1B}[P\\?>;:$+| cnRyrmq0123456789]\u{07}gb/abcdef".utf8))

    /// Takes the pending replies of `emulator`, appends them to `all` and checks them.
    static func takeReplies(from emulator: inout TerminalEmulator, into all: inout [UInt8]) -> String? {
        let replies = emulator.takeReplies()
        all += replies
        if replies.count > TerminalLimits.maxPendingReplyBytes {
            return "\(replies.count) reply bytes over the cap"
        }
        if ReplyProbe.contains(replies, Array(ScreenGrammarGenerator.ReplyConstants.marker.utf8)) {
            return "a reply holds the OSC/DCS marker"
        }
        if let byte = replies.first(where: { !replyAlphabet.contains($0) }) {
            return "reply byte \(byte) is not one of ours"
        }
        let style = emulator.cursorStyle
        guard ScreenCursorStyle(decscusr: style.decscusrNumber) == style else {
            return "cursor style \(style) has no DECSCUSR number"
        }
        return nil
    }
}
