@testable import EditorKit
import Foundation
import Testing

/// Not a gate: measures tokenizing a generated ~10k-line Swift text and prints min/median/max of 3 runs.
struct TokenizerThroughputTests {
    static let lineCount = 10000
    static let runs = 3

    private static let template = [
        "/// Documentation for item %d.",
        "@MainActor public final class Item%d: Sendable {",
        "    let name = \"item \\(%d) 👋\" // trailing comment",
        "    func compute(_ value: Double) -> Double { value * 1.5e3 + 0x%d }",
        "    /* block",
        "       comment %d */",
        "    var values: [Int] = [1, 2, 3, %d]",
        "}",
    ]

    private func makeLines() -> [String] {
        (0 ..< Self.lineCount).map { index in
            Self.template[index % Self.template.count].replacingOccurrences(of: "%d", with: String(index))
        }
    }

    @Test func tokenizesTenThousandSwiftLines() {
        let lines = makeLines()
        let clock = ContinuousClock()
        var durations: [Duration] = []
        var tokenCount = 0
        for _ in 0 ..< Self.runs {
            var cache = LineStateCache(tokenizer: SyntaxLanguage.swift.tokenizer, lineCount: lines.count)
            var count = 0
            let duration = clock.measure {
                cache.relex(from: 0, lines: { lines[$0] }, visit: { _, tokens in count += tokens.count })
            }
            durations.append(duration)
            tokenCount = count
        }
        durations.sort()
        #expect(tokenCount > Self.lineCount)
        print(
            "Tokenizer throughput: \(Self.lineCount) Swift lines, \(tokenCount) tokens;",
            "min \(durations[0]), median \(durations[Self.runs / 2]), max \(durations[Self.runs - 1])"
        )
    }
}
