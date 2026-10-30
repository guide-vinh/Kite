/// A Quick Open result: an index entry, its score and the matched characters.
public struct FuzzyMatch: Sendable, Equatable {
    public let entry: IndexedEntry
    /// Higher is better. Only comparable between matches of the same query.
    public let score: Int
    /// Positions of the matched characters as **UTF-16 offsets** into `entry.relativePath`, ascending (the unit
    /// `NSAttributedString`/`NSRange` use for highlighting).
    public let matchedOffsets: [Int]

    public init(entry: IndexedEntry, score: Int, matchedOffsets: [Int]) {
        self.entry = entry
        self.score = score
        self.matchedOffsets = matchedOffsets
    }
}
