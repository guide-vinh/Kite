import Foundation

/// The generated 50 MB fixtures of the throughput and `cat` measurements (brief T17 M1/M2, TE-PERF-01/02), from a
/// seed (nothing checked in). Lines end with CR LF, so the bytes mean the same fed headless or `cat` through a PTY.
///
/// - `plain`: printable ASCII words, lines of 0 … 119 columns.
/// - `mixed`: the same words between SGR changes (16 colours, 256 colours, truecolor foreground and background,
///   bold / underline, resets), Vietnamese in NFC and in NFD, CJK and emoji (with a skin tone and a ZWJ family).
struct TermPerfFixture {
    enum Kind: String, CaseIterable {
        case plain
        case mixed
    }

    /// Fixture size: 50 MB (10^6 bytes each).
    static let byteCount = 50 * 1_000_000
    static let seed: UInt64 = 0x7E17_7E17
    private static let lineEnd = Array("\r\n".utf8)
    private static let maxLineColumns: UInt64 = 120
    private static let maxWordLength: UInt64 = 10
    private static let wordCharacters = Array(
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_./:".utf8
    )
    private static let space = UInt8(ascii: " ")
    /// Mixed: one token in this many ends the line.
    private static let lineFeedOdds: UInt64 = 10
    private static let vietnamese = "Tiếng Việt có dấu: Ẫ Ổ Ở Ệ Ự ằ ẫ ộ ữ"
    private static let nfc = Array(vietnamese.precomposedStringWithCanonicalMapping.utf8)
    private static let nfd = Array(vietnamese.decomposedStringWithCanonicalMapping.utf8)
    private static let cjk = Array("中文字符測試 日本語 한국어".utf8)
    private static let emoji = Array("😀 🚀 ✨ 👍🏽 👨‍👩‍👧".utf8)
    private static let mixedTokenKinds: UInt64 = 10
    private static let paletteSize: UInt64 = 256
    private static let ansiColours: UInt64 = 8

    private var random: RenderSplitMix64

    init(seed: UInt64 = Self.seed) {
        random = RenderSplitMix64(seed: seed)
    }

    /// `byteCount` bytes of `kind` (the last line may be cut).
    static func make(_ kind: Kind, byteCount: Int = Self.byteCount) -> [UInt8] {
        var generator = TermPerfFixture()
        var bytes: [UInt8] = []
        bytes.reserveCapacity(byteCount + Int(maxLineColumns) * 4)
        while bytes.count < byteCount {
            switch kind {
            case .plain: generator.appendPlainLine(to: &bytes)
            case .mixed: generator.appendMixedToken(to: &bytes)
            }
        }
        bytes.removeLast(bytes.count - byteCount)
        return bytes
    }

    private mutating func appendPlainLine(to bytes: inout [UInt8]) {
        let columns = Int(random.next() % Self.maxLineColumns)
        var used = 0
        while used < columns {
            let word = appendWord(to: &bytes, limit: columns - used)
            used += word
            if used < columns {
                bytes.append(Self.space)
                used += 1
            }
        }
        bytes += Self.lineEnd
    }

    /// Appends a word of at most `limit` characters; returns its length.
    private mutating func appendWord(to bytes: inout [UInt8], limit: Int) -> Int {
        let length = min(Int(random.next() % Self.maxWordLength) + 1, limit)
        for _ in 0 ..< length {
            bytes.append(Self.wordCharacters[Int(random.next() % UInt64(Self.wordCharacters.count))])
        }
        return length
    }

    private mutating func appendMixedToken(to bytes: inout [UInt8]) {
        switch random.next() % Self.mixedTokenKinds {
        case 0: bytes += sgr("\(30 + random.next() % Self.ansiColours)")
        case 1: bytes += sgr("1;\(90 + random.next() % Self.ansiColours)")
        case 2: bytes += sgr("38;5;\(random.next() % Self.paletteSize)")
        case 3: bytes += sgr("38;2;\(channel());\(channel());\(channel())")
        case 4: bytes += sgr("4;48;2;\(channel());\(channel());\(channel())")
        case 5: bytes += random.next() % 2 == 0 ? Self.nfc : Self.nfd
        case 6: bytes += random.next() % 2 == 0 ? Self.cjk : Self.emoji
        case 7: bytes += sgr("0")
        default: _ = appendWord(to: &bytes, limit: Int(Self.maxWordLength))
        }
        bytes.append(Self.space)
        if random.next() % Self.lineFeedOdds == 0 {
            bytes += Self.lineEnd
        }
    }

    private mutating func channel() -> UInt64 {
        random.next() % Self.paletteSize
    }

    private func sgr(_ parameters: String) -> [UInt8] {
        Array("\u{1B}[\(parameters)m".utf8)
    }
}
