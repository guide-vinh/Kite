/// Every candidate that matched the previous Quick Open query, so that the next keystroke only scores those.
///
/// Sound because a path that matches a query also matches every prefix of it (the query must be a subsequence of the
/// path): when the new query only appends characters to the previous one, nothing outside the survivors can match.
/// Any other edit (deletion, replacement, paste of a different text, the same query again) scores the whole corpus.
/// The owner drops the survivors whenever the corpus changes.
struct FuzzySurvivors: Equatable {
    /// The folded query (`FuzzyMatcher.query`) the survivors matched.
    let query: [UInt16]
    /// Corpus indices of every candidate that matched `query` (all of them, not only the top results), ascending.
    let indices: [Int]

    /// The corpus indices to score for `next`: the survivors when `next` strictly extends `query`, otherwise `nil`
    /// (score everything).
    func candidates(for next: [UInt16]) -> [Int]? {
        guard next.count > query.count, next.starts(with: query) else { return nil }
        return indices
    }
}
