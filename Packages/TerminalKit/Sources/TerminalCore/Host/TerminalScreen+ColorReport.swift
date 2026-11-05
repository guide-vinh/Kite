import Foundation

/// OSC 10 / 11 / 12 dynamic colours (TE-SEQ-32, xterm `ctlseqs`). Each `?` is a query answered with
/// `OSC Ps ; rgb:rrrr/gggg/bbbb` from `configuration.reportColors` (8-bit channel `c` → `c * 0x101`, lower-case hex),
/// ended like the query (BEL or ST). As in xterm, each further `;`-separated item addresses the next colour
/// (`OSC 10;?;?` asks for 10 and 11); items past 12 are dropped. A colour set (any item other than `?`) is ignored:
/// the theme owns the colours. The sequence counts as handled when at least one query was answered, else ignored.
extension TerminalScreen {
    private static let query: [UInt8] = [UInt8(ascii: "?")]

    mutating func reportDynamicColors(_ command: OSCCommand, terminator: StringTerminator) -> SequenceOutcome {
        var answered = false
        for (offset, item) in command.fields.enumerated() {
            let number = command.number + offset
            guard number <= OSCNumber.cursorColor else {
                break
            }
            guard item.elementsEqual(Self.query) else {
                continue
            }
            sendReply(colorReport(number: number, terminator: terminator))
            answered = true
        }
        return answered ? .handled : .ignored
    }

    /// `ESC ] number ; rgb:rrrr/gggg/bbbb` + BEL or `ESC \`, from our configuration only.
    private func colorReport(number: Int, terminator: StringTerminator) -> [UInt8] {
        let colors = host.configuration.reportColors
        let color = switch number {
        case OSCNumber.foreground: colors.foreground
        case OSCNumber.cursorColor: colors.cursor
        default: colors.background
        }
        var bytes = [ReplyByte.esc, ReplyByte.oscIntroducer] + TerminalReply.decimal(number)
        bytes.append(ReplyByte.separator)
        bytes += ReplyByte.rgbPrefix
        for (index, channel) in [color.red, color.green, color.blue].enumerated() {
            if index > 0 {
                bytes.append(ReplyByte.channelSeparator)
            }
            bytes += Self.channelHex(channel)
        }
        switch terminator {
        case .bel: bytes.append(ReplyByte.bel)
        case .st: bytes += [ReplyByte.esc, ReplyByte.stringTerminatorFinal]
        }
        return bytes
    }

    /// The 16-bit form of `channel` as `ReplyByte.channelHexDigits` lower-case hex digits.
    private static func channelHex(_ channel: UInt8) -> [UInt8] {
        let digits = String(Int(channel) * ReplyByte.channelScale, radix: ReplyByte.hexRadix)
        let padding = [UInt8](repeating: ReplyByte.hexPadding, count: ReplyByte.channelHexDigits - digits.count)
        return padding + Array(digits.utf8)
    }
}
