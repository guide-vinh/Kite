import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

/// Edge inputs of the pointer-based scan (`FuzzyCorpus`, `FuzzyBandScorer`) and of `ProjectFileIndex`: empty and
/// one-unit paths, one-unit, empty and over-long queries, stale subsets. No crash, and scores equal the full table.
struct FuzzyEdgeCaseTests {
    private static let loggerFactory = LoggerFactory(subsystem: "FileSystemKitTests")
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private static let unlimited = 10000
    private static let paths = ["", "a", "b", "é", "ab", "a/b", "src/a.swift"]
    private static let longQuery = "abcdefghijklmnopqrstuvwxyz"

    private static func candidates(_ paths: [String] = paths) -> [FuzzyCandidate] {
        paths.map { FuzzyCandidate(entry: IndexedEntry(relativePath: $0, isDirectory: false)) }
    }

    /// `FuzzyBandScorer.best` on its own, with scratch sized as the corpus would size it.
    private func bandScore(_ query: [UInt16], _ candidate: FuzzyCandidate) -> Int32? {
        let width = candidate.folded.count
        let rows = UnsafeMutablePointer<Int32>.allocate(capacity: 2 * width)
        let low = UnsafeMutablePointer<Int>.allocate(capacity: query.count)
        let high = UnsafeMutablePointer<Int>.allocate(capacity: query.count)
        defer {
            rows.deallocate()
            low.deallocate()
            high.deallocate()
        }
        // A non-empty stand-in buffer keeps the pointers valid for an empty query or path; with the guards in
        // `best` nothing is read from them then.
        let queryUnits = query.isEmpty ? [0] : query
        let units = candidate.folded.isEmpty ? [0] : candidate.folded
        let bonus = candidate.positionBonus.isEmpty ? [0] : candidate.positionBonus
        return queryUnits.withUnsafeBufferPointer { queryBuffer in
            units.withUnsafeBufferPointer { unitBuffer in
                bonus.withUnsafeBufferPointer { bonusBuffer in
                    guard let queryBase = queryBuffer.baseAddress, let unitBase = unitBuffer.baseAddress,
                          let bonusBase = bonusBuffer.baseAddress else { return nil }
                    let scorer = FuzzyBandScorer(
                        query: queryBase, queryCount: query.count, units: unitBase, bonus: bonusBase, width: width
                    )
                    return scorer.best(rows: rows, low: low, high: high)
                }
            }
        }
    }

    private func corpusScores(_ query: String, among subset: [Int]? = nil) -> (Bool, [Int: Int]) {
        var scanned: [Int: Int] = [:]
        let corpus = FuzzyCorpus(Self.candidates())
        let completed = corpus.scores(
            query: FuzzyMatcher(query: query).query, among: subset, cancellationStride: 1
        ) { index, score in
            scanned[index] = Int(score)
        }
        return (completed, scanned)
    }

    @Test(arguments: ["a", "b", "é", "ab", "/", "s", "", longQuery])
    func bandScorerEqualsTheFullTableOnEdgeInputs(_ query: String) {
        let matcher = FuzzyMatcher(query: query)
        for candidate in Self.candidates() {
            let band = bandScore(matcher.query, candidate).map(Int.init)
            #expect(band == matcher.match(candidate)?.score, "\(query) in \(candidate.entry.relativePath)")
        }
    }

    @Test func emptyQueryOrPathScoresNothing() throws {
        let empty = try #require(Self.candidates([""]).first)

        #expect(bandScore([], empty) == nil)
        #expect(bandScore(FuzzyMatcher(query: "a").query, empty) == nil)
        #expect(bandScore([], Self.candidates(["abc"])[0]) == nil, "empty query, non-empty path")
    }

    @Test(arguments: ["a", "b", "é", "ab", "", longQuery])
    func corpusScanAgreesWithTheMatcherOnEdgeInputs(_ query: String) {
        let matcher = FuzzyMatcher(query: query)
        let (completed, scanned) = corpusScores(query)

        #expect(completed)
        for (index, candidate) in Self.candidates().enumerated() {
            #expect(scanned[index] == matcher.match(candidate)?.score, "\(query) in \(Self.paths[index])")
        }
    }

    @Test func staleOrOutOfRangeSubsetIndicesAreSkipped() {
        let (fullCompleted, full) = corpusScores("a")
        let (completed, narrowed) = corpusScores("a", among: [-1, 1, 4, Self.paths.count, Self.paths.count + 5, .max])

        #expect(fullCompleted)
        #expect(completed)
        #expect(narrowed == full.filter { [1, 4].contains($0.key) })
    }

    @Test func subsetOnAnEmptyCorpusVisitsNothing() {
        var visited = 0
        let completed = FuzzyCorpus([]).scores(
            query: FuzzyMatcher(query: "a").query, among: [0, 1, 2], cancellationStride: 1
        ) { _, _ in visited += 1 }

        #expect(completed)
        #expect(visited == 0)
    }

    @Test func indexHandlesEmptyOneUnitAndOverlongQueries() async throws {
        let entries = Self.paths.map { IndexedEntry(relativePath: $0, isDirectory: false) }
        let index = ProjectFileIndex(
            gitEnumerator: nil, walkEnumerator: FakeProjectEnumerator(.success(entries)),
            loggerFactory: Self.loggerFactory
        )
        try await index.rebuild(root: Self.root, options: FileIndexOptions())

        #expect(await index.search("", limit: Self.unlimited).isEmpty)
        #expect(await index.search("   ", limit: Self.unlimited).isEmpty)
        #expect(await index.search(Self.longQuery, limit: Self.unlimited).isEmpty)
        let single = await index.search("b", limit: Self.unlimited).map(\.entry.relativePath)
        #expect(Set(single) == ["b", "ab", "a/b"])
    }
}
