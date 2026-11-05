/// Reply bytes as readable text for `<name>.replies.txt`: one reply per line (a new line starts at every ESC that is
/// not the first byte of an `ESC \` string terminator), ESC written `\e`, BEL `\a`, `\` written `\\`, printable
/// ASCII as is and any other byte as `\xHH`. Every line ends in `\n`; no replies give an empty text.
enum ReplyText {
    private static let esc: UInt8 = 0x1B
    private static let bel: UInt8 = 0x07
    private static let backslash = UInt8(ascii: "\\")
    private static let printable = UInt8(0x20) ... UInt8(0x7E)
    private static let hexRadix = 16
    private static let hexDigits = 2

    static func text(of replies: [UInt8]) -> String {
        lines(of: replies).map { escaped($0) + "\n" }.joined()
    }

    /// The replies cut before every ESC that does not start an `ESC \`.
    static func lines(of replies: [UInt8]) -> [[UInt8]] {
        var lines: [[UInt8]] = []
        for (index, byte) in replies.enumerated() {
            let startsString = index + 1 < replies.count && replies[index + 1] == backslash
            if lines.isEmpty || (byte == esc && !startsString) {
                lines.append([])
            }
            lines[lines.count - 1].append(byte)
        }
        return lines
    }

    private static func escaped(_ bytes: [UInt8]) -> String {
        bytes.map { byte in
            switch byte {
            case esc: "\\e"
            case bel: "\\a"
            case backslash: "\\\\"
            case printable: String(UnicodeScalar(byte))
            default: "\\x" + hex(byte)
            }
        }.joined()
    }

    private static func hex(_ byte: UInt8) -> String {
        let digits = String(byte, radix: hexRadix)
        return String(repeating: "0", count: hexDigits - digits.count) + digits
    }
}
