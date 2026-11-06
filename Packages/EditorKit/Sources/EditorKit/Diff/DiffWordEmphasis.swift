/// The changed spans inside one −/+ line pair: the lines are split into words, whitespace runs and single punctuation
/// marks, and the longest common subsequence of those pieces stays plain. Offsets are UTF-16.
///
/// A pair with too little in common gets no emphasis (the whole line would be marked, which says nothing). A pair too
/// long to compare piece by piece marks its changed middle as one span.
public enum DiffWordEmphasis {
    public struct Spans: Sendable, Equatable {
        public let old: [Range<Int>]
        public let new: [Range<Int>]

        public static let none = Spans(old: [], new: [])

        public init(old: [Range<Int>], new: [Range<Int>]) {
            self.old = old
            self.new = new
        }
    }

    struct Piece: Equatable {
        let text: Substring
        let range: Range<Int>
    }

    public static func spans(old: String, new: String) -> Spans {
        guard old != new,
              old.utf16.count <= DiffLimits.maxAnalyzedLineLength,
              new.utf16.count <= DiffLimits.maxAnalyzedLineLength
        else { return .none }
        let oldPieces = pieces(of: old)
        let newPieces = pieces(of: new)
        var prefix = 0
        while prefix < min(oldPieces.count, newPieces.count), oldPieces[prefix].text == newPieces[prefix].text {
            prefix += 1
        }
        var suffix = 0
        while suffix < min(oldPieces.count, newPieces.count) - prefix,
              oldPieces[oldPieces.count - 1 - suffix].text == newPieces[newPieces.count - 1 - suffix].text
        {
            suffix += 1
        }
        let oldMiddle = Array(oldPieces[prefix ..< oldPieces.count - suffix])
        let newMiddle = Array(newPieces[prefix ..< newPieces.count - suffix])
        let kept = commonPairs(oldMiddle, newMiddle)
        let result = Spans(
            old: merged(changed(oldMiddle, keeping: Set(kept.map(\.0)))),
            new: merged(changed(newMiddle, keeping: Set(kept.map(\.1))))
        )
        return isSimilarEnough(result, old: old, new: new) ? result : .none
    }

    /// Words (letters, digits, `_`), runs of whitespace, and every other character alone.
    static func pieces(of text: String) -> [Piece] {
        var pieces: [Piece] = []
        var index = text.startIndex
        var offset = 0
        while index < text.endIndex {
            let first = text[index]
            var end = text.index(after: index)
            if let matches = runRule(for: first) {
                while end < text.endIndex, matches(text[end]) {
                    end = text.index(after: end)
                }
            }
            let piece = text[index ..< end]
            let length = piece.utf16.count
            pieces.append(Piece(text: piece, range: offset ..< offset + length))
            offset += length
            index = end
        }
        return pieces
    }

    private static func runRule(for character: Character) -> ((Character) -> Bool)? {
        if character.isWhitespace {
            return { $0.isWhitespace }
        }
        if isWordCharacter(character) {
            return { isWordCharacter($0) }
        }
        return nil
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_"
    }

    /// Index pairs of a longest common subsequence; empty beyond `maxEmphasisComparisons`.
    private static func commonPairs(_ old: [Piece], _ new: [Piece]) -> [(Int, Int)] {
        guard !old.isEmpty, !new.isEmpty, old.count * new.count <= DiffLimits.maxEmphasisComparisons else {
            return []
        }
        let width = new.count + 1
        var lengths = [Int](repeating: 0, count: (old.count + 1) * width)
        for row in stride(from: old.count - 1, through: 0, by: -1) {
            for column in stride(from: new.count - 1, through: 0, by: -1) {
                lengths[row * width + column] = old[row].text == new[column].text
                    ? lengths[(row + 1) * width + column + 1] + 1
                    : max(lengths[(row + 1) * width + column], lengths[row * width + column + 1])
            }
        }
        var pairs: [(Int, Int)] = []
        var row = 0
        var column = 0
        while row < old.count, column < new.count {
            if old[row].text == new[column].text {
                pairs.append((row, column))
                row += 1
                column += 1
            } else if lengths[(row + 1) * width + column] >= lengths[row * width + column + 1] {
                row += 1
            } else {
                column += 1
            }
        }
        return pairs
    }

    private static func changed(_ pieces: [Piece], keeping kept: Set<Int>) -> [Range<Int>] {
        pieces.indices.filter { !kept.contains($0) }.map { pieces[$0].range }
    }

    /// Joins touching ranges.
    private static func merged(_ ranges: [Range<Int>]) -> [Range<Int>] {
        var result: [Range<Int>] = []
        for range in ranges {
            if let last = result.last, last.upperBound == range.lowerBound {
                result[result.count - 1] = last.lowerBound ..< range.upperBound
            } else {
                result.append(range)
            }
        }
        return result
    }

    private static func isSimilarEnough(_ spans: Spans, old: String, new: String) -> Bool {
        let total = old.utf16.count + new.utf16.count
        let changed = (spans.old + spans.new).reduce(0) { $0 + $1.count }
        return Double(total - changed) >= Double(total) * DiffLimits.minEmphasisSimilarity
    }
}
