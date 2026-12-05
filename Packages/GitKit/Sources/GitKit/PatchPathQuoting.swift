import CoreKit

/// Writes a path into a patch header the way `git apply` reads it back exactly: plain when every byte is printable
/// ASCII other than `"`, `\` and space, otherwise C-quoted (`"a/tie\341\272\277ng.txt"`), as git's own `quote_c_style`
/// does. Spaces are quoted too (git itself leaves them bare), so `diff --git` never has to guess where a name ends.
/// Pure: no I/O.
enum PatchPathQuoting {
    static let quote = UInt8(ascii: "\"")
    static let backslash = UInt8(ascii: "\\")
    static let space = UInt8(ascii: " ")
    static let firstPrintable = UInt8(ascii: "!")
    static let lastPrintable = UInt8(ascii: "~")
    /// Single-letter escapes `git apply` understands, by byte.
    static let letterEscapes: [UInt8: UInt8] = [
        0x07: UInt8(ascii: "a"), 0x08: UInt8(ascii: "b"), 0x09: UInt8(ascii: "t"), 0x0A: UInt8(ascii: "n"),
        0x0B: UInt8(ascii: "v"), 0x0C: UInt8(ascii: "f"), 0x0D: UInt8(ascii: "r"),
    ]
    static let octalDigitCount = 3
    static let octalRadix: UInt8 = 8
    static let zeroDigit = UInt8(ascii: "0")

    /// `prefix` (`a/` or `b/`) followed by `path`, quoted when needed.
    static func name(_ prefix: String, _ path: GitRepositoryPath) -> [UInt8] {
        let bytes = Array(prefix.utf8) + path.bytes
        guard bytes.contains(where: needsQuoting) else { return bytes }
        var quoted = [quote]
        for byte in bytes {
            quoted += escaped(byte)
        }
        quoted.append(quote)
        return quoted
    }

    private static func needsQuoting(_ byte: UInt8) -> Bool {
        byte == quote || byte == backslash || !(firstPrintable ... lastPrintable).contains(byte)
    }

    private static func escaped(_ byte: UInt8) -> [UInt8] {
        if byte == quote || byte == backslash {
            return [backslash, byte]
        }
        if let letter = letterEscapes[byte] {
            return [backslash, letter]
        }
        if byte == space || !needsQuoting(byte) {
            return [byte]
        }
        var digits: [UInt8] = []
        var value = byte
        for _ in 0 ..< octalDigitCount {
            digits.insert(zeroDigit + value % octalRadix, at: 0)
            value /= octalRadix
        }
        return [backslash] + digits
    }
}
