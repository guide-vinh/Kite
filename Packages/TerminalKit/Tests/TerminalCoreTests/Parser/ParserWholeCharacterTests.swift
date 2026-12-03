@testable import TerminalCore
import Testing

/// RESTOREPERF: the buffer path decodes complete two- and three-byte UTF-8 characters at once (`VTParser+UTF8`).
/// Around every rule the stream decoder has (C1, the `E0`/`ED` bounds, four-byte characters, ill-formed and cut
/// sequences) it must give exactly the closure path's actions, whole and in every split.
struct ParserWholeCharacterTests {
    static let maxChunk = 5

    static let input: [UInt8] = FixtureBytes.text("aé中b")
        + [0xC2, 0x85] // NEL as UTF-8: a C1 code point, dropped
        + [0xC2, 0xA0, 0xDF, 0xBF] // U+00A0, U+07FF
        + [0xE0, 0xA0, 0x80, 0xE0, 0x80, 0x80] // U+0800; E0 80 is overlong
        + [0xED, 0x9F, 0xBF, 0xED, 0xA0, 0x80] // U+D7FF; ED A0 is a surrogate
        + [0xEF, 0xBF, 0xBF, 0xF0, 0x9F, 0x98, 0x80] // U+FFFF, U+1F600
        + [0xC2, 0x41, 0xE4, 0xB8, 0x41, 0xE4, 0x41] // cut short by ASCII
        + [0x80, 0xBF, 0xFF, 0xC0, 0xAF] // lone continuations, FF, overlong C0
        + FixtureBytes.lf + FixtureBytes.text("Tiếng Việt 日本語") + [0xE4, 0xB8] // ends cut

    @Test func wholeAndEverySplitGiveTheClosurePathActions() {
        let expected = FixtureRunner.run(Self.input, splits: [])
        for chunk in 1 ... Self.maxChunk {
            var target = WholeCharacterRecordingTarget()
            var parser = VTParser()
            var start = 0
            while start < Self.input.count {
                let end = min(start + chunk, Self.input.count)
                Self.input[start ..< end].withUnsafeBufferPointer { _ = parser.feed($0, into: &target) }
                start = end
            }
            #expect(FixtureRunner.coalesced(target.actions) == expected.actions, "chunk \(chunk)")
            #expect(parser.bufferedByteCount == expected.parser.bufferedByteCount, "chunk \(chunk)")
        }
    }

    @Test func onlyPlainTwoAndThreeByteCharactersAreDecodedAtOnce() {
        let decode = { (bytes: [UInt8]) in
            bytes.withUnsafeBufferPointer { VTParser.wholeCharacter(in: $0, at: 0) }
        }
        #expect(decode([0xC3, 0xA9])?.scalar == "é" && decode([0xC3, 0xA9])?.length == 2)
        #expect(decode([0xE4, 0xB8, 0xAD])?.scalar == "中" && decode([0xE4, 0xB8, 0xAD])?.length == 3)
        #expect(decode([0xC2, 0x85]) == nil, "C1")
        #expect(decode([0xE0, 0xA0, 0x80]) == nil, "E0 goes byte by byte")
        #expect(decode([0xED, 0x9F, 0xBF]) == nil, "ED goes byte by byte")
        #expect(decode([0xF0, 0x9F, 0x98, 0x80]) == nil, "four bytes go byte by byte")
        #expect(decode([0xE4, 0xB8]) == nil, "cut short")
        #expect(decode([0xC2, 0x41]) == nil, "ill-formed")
    }
}

/// Records what the buffer path delivers, ASCII runs as `.printRun`s.
private struct WholeCharacterRecordingTarget: VTParserTarget {
    var actions: [TerminalAction] = []
    let isWorkBudgetSpent = false

    mutating func apply(_ action: TerminalAction) {
        actions.append(action)
    }

    mutating func printASCII(_ bytes: UnsafeBufferPointer<UInt8>) {
        actions.append(.printRun(bytes.map { Unicode.Scalar($0) }))
    }
}
