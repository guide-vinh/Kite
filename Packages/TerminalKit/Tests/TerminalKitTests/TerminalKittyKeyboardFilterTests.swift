@testable import TerminalKit
import Testing

/// `TerminalKittyKeyboardFilter`: the kitty keyboard protocol's push, pop, set and query sequences are dropped, every
/// other byte passes unchanged and in order, also when a sequence is split over chunks.
struct TerminalKittyKeyboardFilterTests {
    private static let kittySequences = [
        "\u{1B}[>1u", "\u{1B}[>5u", "\u{1B}[>31u", "\u{1B}[<u", "\u{1B}[<2u", "\u{1B}[=5;1u", "\u{1B}[?u",
    ]
    /// Look alike, but are not the kitty protocol: restore cursor, DECSET, DA2, XTMODKEYS, DA3, SGR, a CSI with an
    /// intermediate, a lone ESC before text.
    private static let otherSequences = [
        "\u{1B}[u", "\u{1B}[?1049h", "\u{1B}[>c", "\u{1B}[>4;1m", "\u{1B}[=c", "\u{1B}[1;31m", "\u{1B}[> u", "\u{1B}x",
    ]

    private func filtered(_ chunks: [String]) -> String {
        var filter = TerminalKittyKeyboardFilter()
        let bytes = chunks.flatMap { Array(filter.filter(Array($0.utf8)[...])) }
        return String(decoding: bytes, as: UTF8.self)
    }

    @Test(arguments: kittySequences)
    func kittySequencesAreDropped(sequence: String) {
        #expect(filtered(["a\(sequence)b"]) == "ab")
    }

    @Test(arguments: otherSequences)
    func otherSequencesPassUnchanged(sequence: String) {
        #expect(filtered(["a\(sequence)b"]) == "a\(sequence)b")
    }

    /// Every split point of a stream mixing both kinds gives the same output as the whole stream.
    @Test func aSequenceSplitOverChunksIsFound() {
        let stream = "x\u{1B}[>5uy\u{1B}[?1049hz\u{1B}[?u\u{1B}\u{1B}[<u."
        let expected = "xy\u{1B}[?1049hz\u{1B}."
        #expect(filtered([stream]) == expected)
        let bytes = Array(stream.utf8)
        for split in 1 ..< bytes.count {
            let chunks = [bytes[..<split], bytes[split...]].map { String(decoding: $0, as: UTF8.self) }
            #expect(filtered(chunks) == expected, "split at \(split)")
        }
    }

    @Test func aHeldStartWaitsForTheNextChunk() {
        var filter = TerminalKittyKeyboardFilter()
        #expect(filter.filter(Array("ok\u{1B}[>".utf8)[...]) == Array("ok".utf8)[...])
        #expect(filter.filter(Array("1h".utf8)[...]) == Array("\u{1B}[>1h".utf8)[...])
    }

    @Test func textWithoutEscapeIsReturnedAsIs() {
        var filter = TerminalKittyKeyboardFilter()
        let chunk = Array("plain text, ế".utf8)[...]
        #expect(filter.filter(chunk) == chunk)
    }

    /// A digit run longer than the held limit is not a real kitty sequence: it passes on, `u` and all.
    @Test func anOverlongParameterRunPassesOn() {
        let digits = String(repeating: "1", count: TerminalKitLimits.maxHeldKittyKeyboardSequenceBytes)
        let sequence = "\u{1B}[>\(digits)u"
        #expect(filtered([sequence]) == sequence)
    }
}
