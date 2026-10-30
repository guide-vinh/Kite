import CoreKit
@testable import FileSystemKit
import Testing

/// `FuzzySurvivors` (when a keystroke may narrow) and `FuzzyCorpus` scanning a subset. Pure.
struct FuzzyNarrowingTests {
    private func folded(_ query: String) -> [UInt16] {
        FuzzyMatcher(query: query).query
    }

    @Test func onlyAStrictExtensionOfThePreviousQueryNarrows() {
        let survivors = FuzzySurvivors(query: folded("vie"), indices: [2, 5, 9])

        #expect(survivors.candidates(for: folded("view")) == [2, 5, 9])
        #expect(survivors.candidates(for: folded("viewc")) == [2, 5, 9])
        #expect(survivors.candidates(for: folded("VIEW")) == [2, 5, 9], "case-folded like the matcher")
        #expect(survivors.candidates(for: folded("vi e w")) == [2, 5, 9], "whitespace is ignored like the matcher")
        #expect(survivors.candidates(for: folded("vie")) == nil, "same query: full scan")
        #expect(survivors.candidates(for: folded("vi")) == nil, "deletion: full scan")
        #expect(survivors.candidates(for: folded("vxe")) == nil, "replacement: full scan")
        #expect(survivors.candidates(for: folded("aview")) == nil, "inserted in front: full scan")
        #expect(survivors.candidates(for: folded("model")) == nil, "pasted other text: full scan")
    }

    @Test func unicodeQueriesCompareInTheMatchersFoldedForm() {
        let survivors = FuzzySurvivors(query: folded("te\u{0323}\u{0302}"), indices: [1])

        #expect(survivors.candidates(for: folded("TỆp")) == [1], "decomposed prefix, composed uppercase query")
        #expect(survivors.candidates(for: folded("tê")) == nil)
    }

    @Test(arguments: ["f", "fobar", "src", "ab", "tệp", "a/b"])
    func subsetScanVisitsOnlyTheSubsetWithTheSameScores(_ query: String) {
        let paths = [
            "src/FooBar.swift", "a/b/c/foo_bar.txt", "fxoxoxbxaxr", "Sources/App/Main.swift", "axb/xab", "x",
            "Te\u{0323}\u{0302}p/tệp.md", "aaaa/bbbb/abab",
        ]
        let candidates = paths.map { FuzzyCandidate(entry: IndexedEntry(relativePath: $0, isDirectory: false)) }
        let corpus = FuzzyCorpus(candidates)
        let matcher = FuzzyMatcher(query: query)
        let subset = [0, 2, 3, 6, 7]
        var full: [Int: Int32] = [:]
        var narrowed: [Int: Int32] = [:]
        var order: [Int] = []

        _ = corpus.scores(query: matcher.query, among: nil, cancellationStride: 1) { full[$0] = $1 }
        let completed = corpus.scores(query: matcher.query, among: subset, cancellationStride: 1) { index, score in
            narrowed[index] = score
            order.append(index)
        }

        #expect(completed)
        #expect(narrowed == full.filter { subset.contains($0.key) })
        #expect(order == order.sorted(), "visited in index order")
    }
}
