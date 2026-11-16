import CoreKit
import TerminalCore

/// Parses OSC 9 and OSC 777 payloads (the bytes after `9;` or `777;`) into `TerminalAgentSignal`s, the same way for
/// both engines (step 50 A3). Pure.
///
/// - OSC 9 whose first field is `4`: progress (`TerminalAgentProgressParser`); a bad state or value is ignored.
/// - OSC 9 whose first field is another ConEmu subcommand number (1…12, e.g. `9;9;<cwd>` that some prompts send at
///   every prompt): ignored, never a notification.
/// - Any other OSC 9: a notification with that text as its body.
/// - OSC 777 `notify ; title ; body` (the body keeps its `;`): a notification; other 777 subcommands are ignored.
///
/// At most `TerminalLimits.maxOSCPayloadBytes` are read (SwiftTerm has no cap of its own); text is decoded as UTF-8
/// (invalid bytes become U+FFFD), line breaks and tabs become spaces (an agent's message may span lines), then it is
/// sanitized and capped like a title (`OSCTitleSanitizer`, NFR-SEC-11).
public enum TerminalAgentSignalParser {
    static let notificationNumber = 9
    static let notifyNumber = 777
    private static let separator = UInt8(ascii: ";")
    private static let notifyKeyword = Array("notify".utf8)
    private static let progressSubcommand = 4
    /// ConEmu's OSC 9 subcommands (`9;1` … `9;12`), none of which is a notification.
    private static let conEmuSubcommands = 1 ... 12

    /// The signal of OSC `number` with `payload`; `nil` for any other number or a payload that means nothing here.
    public static func parse(number: Int, payload: ArraySlice<UInt8>) -> TerminalAgentSignal? {
        let bounded = payload.prefix(TerminalLimits.maxOSCPayloadBytes)
        switch number {
        case notificationNumber:
            return parseNotification(bounded)
        case notifyNumber:
            return parseNotify(bounded)
        default:
            return nil
        }
    }

    private static func parseNotification(_ payload: ArraySlice<UInt8>) -> TerminalAgentSignal? {
        let fields = payload.split(separator: separator, maxSplits: 1, omittingEmptySubsequences: false)
        if let first = fields.first, let subcommand = TerminalAgentProgressParser.decimal(first) {
            if subcommand == progressSubcommand {
                let rest = fields.count > 1 ? fields[1] : []
                return TerminalAgentProgressParser.parse(rest).map(TerminalAgentSignal.progress)
            }
            if conEmuSubcommands.contains(subcommand), fields.count > 1 || payload.count == first.count {
                return nil
            }
        }
        return .attention(TerminalAgentMessage(title: nil, body: text(payload)))
    }

    private static func parseNotify(_ payload: ArraySlice<UInt8>) -> TerminalAgentSignal? {
        let fields = payload.split(separator: separator, maxSplits: 2, omittingEmptySubsequences: false)
        guard let keyword = fields.first, Array(keyword) == notifyKeyword else {
            return nil
        }
        let title = fields.count > 1 ? text(fields[1]) : ""
        let body = fields.count > 2 ? text(fields[2]) : ""
        return .attention(TerminalAgentMessage(title: title.isEmpty ? nil : title, body: body))
    }

    private static let spacedControls: Set<Unicode.Scalar> = ["\n", "\r", "\t"]

    private static func text(_ bytes: ArraySlice<UInt8>) -> String {
        var spaced = String.UnicodeScalarView()
        for scalar in String(decoding: bytes, as: UTF8.self).unicodeScalars {
            spaced.append(spacedControls.contains(scalar) ? " " : scalar)
        }
        return OSCTitleSanitizer.sanitize(String(spaced))
    }
}
