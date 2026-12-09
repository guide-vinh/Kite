import Foundation

/// How scattered a fuzzy match is over a title (UX2-31, pure): the matched characters form runs, and a run that starts
/// inside a word (not at the title's start, after a space or punctuation, or on a camelCase hump) is a mid-word run.
/// Search Everywhere drops matches with more than `Limits.searchEverywhereMaxMidWordRuns` of them, so "view" does
/// not list "Move Line Down" and "find" does not list "Make Friendly", while initials ("tw" → "Tool Windows") and
/// prefixes still match.
enum FuzzyMatchSpread {
    /// The runs of `offsets` (UTF-16 offsets into `text`) that start inside a word.
    static func midWordRuns(in text: String, offsets: [Int]) -> Int {
        let units = Array(text.utf16)
        return HighlightedText.ranges(fromOffsets: offsets).count { !isWordStart(units, at: $0.lowerBound) }
    }

    /// Whether the match is too scattered to list.
    static func isScattered(
        _ text: String,
        offsets: [Int],
        limit: Int = Limits.searchEverywhereMaxMidWordRuns
    ) -> Bool {
        midWordRuns(in: text, offsets: offsets) > limit
    }

    private static func isWordStart(_ units: [UInt16], at index: Int) -> Bool {
        guard index > 0, index < units.count else {
            return true
        }
        let previous = character(units[index - 1])
        let current = character(units[index])
        guard let previous, let current else {
            return true // A surrogate half: not a letter boundary we can judge, so do not count it against the match.
        }
        if !(previous.isLetter || previous.isNumber) {
            return true
        }
        return previous.isLowercase && current.isUppercase
    }

    private static func character(_ unit: UInt16) -> Character? {
        Unicode.Scalar(unit).map(Character.init)
    }
}
