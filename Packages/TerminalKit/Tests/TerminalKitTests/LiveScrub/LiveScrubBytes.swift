/// Byte classes of the live-recording scrubber's hand-written scanners (brief T16 B1). ASCII only; every byte at or
/// above `0x80` is part of a UTF-8 sequence.
enum LiveScrubBytes {
    static let escape: UInt8 = 0x1B
    static let delete: UInt8 = 0x7F
    static let firstPrintable: UInt8 = 0x20
    static let firstNonASCII: UInt8 = 0x80
    static let slash = UInt8(ascii: "/")
    private static let bearerExtras = Set("._~+/=-".utf8)
    private static let runExtras = Set("+/_=-".utf8)
    private static let base64Extras = Set("+/=".utf8)
    private static let pathNameExtras = Set("._-".utf8)

    static func isUpper(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "A") ... UInt8(ascii: "Z")).contains(byte)
    }

    static func isLower(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "a") ... UInt8(ascii: "z")).contains(byte)
    }

    static func isDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0") ... UInt8(ascii: "9")).contains(byte)
    }

    static func isAlphanumeric(_ byte: UInt8) -> Bool {
        isUpper(byte) || isLower(byte) || isDigit(byte)
    }

    /// `[A-Za-z0-9_-]`: the body of `sk-…` keys.
    static func isKeyByte(_ byte: UInt8) -> Bool {
        isAlphanumeric(byte) || byte == UInt8(ascii: "_") || byte == UInt8(ascii: "-")
    }

    /// `[A-Za-z0-9_]`: the body of `github_pat_…` tokens and the word test before a token prefix.
    static func isWordByte(_ byte: UInt8) -> Bool {
        isAlphanumeric(byte) || byte == UInt8(ascii: "_")
    }

    /// `[A-Za-z0-9-]`: the body of Slack `xox?-…` tokens.
    static func isSlackByte(_ byte: UInt8) -> Bool {
        isAlphanumeric(byte) || byte == UInt8(ascii: "-")
    }

    /// `[0-9A-Z]`: the body of AWS access key ids.
    static func isUpperOrDigit(_ byte: UInt8) -> Bool {
        isUpper(byte) || isDigit(byte)
    }

    /// `[A-Za-z0-9._~+/=-]`: a `Bearer` token (RFC 6750 b64token).
    static func isBearerByte(_ byte: UInt8) -> Bool {
        isAlphanumeric(byte) || bearerExtras.contains(byte)
    }

    /// `[A-Za-z0-9+/_=-]`: the alphabet of the long-run rule (base64, base64url, hex).
    static func isRunByte(_ byte: UInt8) -> Bool {
        isAlphanumeric(byte) || runExtras.contains(byte)
    }

    /// `[A-Za-z0-9+/=]`: the base64 body of a PEM block.
    static func isBase64Byte(_ byte: UInt8) -> Bool {
        isAlphanumeric(byte) || base64Extras.contains(byte)
    }

    /// A byte of a folder name after `/Users/`: `[A-Za-z0-9._-]` or any non-ASCII byte.
    static func isPathNameByte(_ byte: UInt8) -> Bool {
        byte >= firstNonASCII || isAlphanumeric(byte) || pathNameExtras.contains(byte)
    }

    /// C0 controls and DEL.
    static func isControl(_ byte: UInt8) -> Bool {
        byte < firstPrintable || byte == delete
    }
}
