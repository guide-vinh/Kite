import CoreKit

/// Case-insensitive fuzzy matching of a Quick Open query against index paths. Pure.
///
/// The query's characters must appear in the path in order. Among all such alignments the best score is chosen by
/// dynamic programming (`FuzzyScoring`) over the NFC form of path and query: contiguous runs, starts of words
/// (after `/ _ - . space`, camelCase humps) and characters of the file name score higher, gaps cost. Whitespace in
/// the query is ignored.
public struct FuzzyMatcher: Sendable {
    /// The folded query units (whitespace removed).
    let query: [UInt16]

    public init(query: String) {
        self.query = FuzzyCandidate.foldedQuery(query)
    }

    public var isEmpty: Bool {
        query.isEmpty
    }

    /// The full match: score and UTF-16 offsets of the matched characters; `nil` when the path does not match.
    public func match(_ candidate: FuzzyCandidate) -> FuzzyMatch? {
        guard let table = scoreTable(candidate) else { return nil }
        let (score, offsets) = table.bestAlignment()
        let matched = candidate.sourceOffsets(offsets)
        return FuzzyMatch(
            entry: candidate.entry, score: Int(score), matchedOffsets: nameOffsets(candidate, best: matched) ?? matched
        )
    }

    /// The offsets (into the whole path) of the query's best alignment inside the last path component, when the best
    /// alignment of the path reaches into the folders and the last component alone can hold the query: a highlight
    /// belongs in the name whenever the name can match. The score stays the path's, so ranking is unchanged.
    private func nameOffsets(_ candidate: FuzzyCandidate, best: [Int]) -> [Int]? {
        let path = candidate.entry.relativePath
        guard let slash = path.lastIndex(of: "/") else { return nil }
        let nameIndex = path.index(after: slash)
        let nameStart = path.utf16.distance(from: path.startIndex, to: nameIndex)
        guard let first = best.first, first < nameStart else { return nil }
        let name = FuzzyCandidate(
            entry: IndexedEntry(relativePath: String(path[nameIndex...]), isDirectory: candidate.entry.isDirectory)
        )
        guard let table = scoreTable(name) else { return nil }
        return name.sourceOffsets(table.bestAlignment().1).map { $0 + nameStart }
    }

    /// Greedy left-to-right check that every query unit occurs in order.
    func isSubsequence(_ text: [UInt16]) -> Bool {
        var position = 0
        for unit in text where position < query.count && unit == query[position] {
            position += 1
        }
        return position == query.count
    }

    private func scoreTable(_ candidate: FuzzyCandidate) -> FuzzyScoreTable? {
        guard !query.isEmpty, candidate.folded.count >= query.count, isSubsequence(candidate.folded) else {
            return nil
        }
        let table = FuzzyScoreTable(query: query, candidate: candidate)
        return table.best > FuzzyScoring.impossible ? table : nil
    }
}
