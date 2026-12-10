import Foundation

/// The text a Find in Files result row shows for a matching line: leading indentation dropped, a long line cut so
/// its first match stays visible ("…" marks a cut), and the match ranges moved to the shown text. Pure.
struct SearchSnippet: Equatable, Sendable {
    static let ellipsis = "…"

    /// The text to show.
    let text: String
    /// The matches as UTF-16 ranges into `text` (only the parts that are shown).
    let ranges: [Range<Int>]

    /// - Parameters:
    ///   - line: the whole matching line.
    ///   - ranges: the matches as UTF-16 ranges into `line`, ascending.
    ///   - leadingCharacters: characters kept before the first match when the line's head is cut.
    ///   - maxCharacters: characters shown at most (the ellipses not counted).
    init(
        line: String,
        ranges: [Range<Int>],
        leadingCharacters: Int = Limits.findSnippetLeadingCharacters,
        maxCharacters: Int = Limits.findSnippetMaxCharacters
    ) {
        let characters = Array(line)
        let indentation = characters.prefix { $0 == " " || $0 == "\t" }.count
        let firstMatch = ranges.first.map { CharacterColumn.location(of: $0, in: line).column - 1 } ?? indentation
        let start = min(firstMatch, max(indentation, firstMatch - max(leadingCharacters, 0)))
        let end = min(characters.count, start + max(maxCharacters, 0))
        let isHeadCut = start > indentation
        let prefix = isHeadCut ? Self.ellipsis : ""
        let suffix = end < characters.count ? Self.ellipsis : ""
        let shown = String(characters[start ..< max(start, end)])
        text = prefix + shown + suffix

        let droppedUnits = String(characters[..<start]).utf16.count
        let shift = prefix.utf16.count - droppedUnits
        let shownStart = prefix.utf16.count
        let shownEnd = shownStart + shown.utf16.count
        self.ranges = ranges.compactMap { range in
            let lower = max(range.lowerBound + shift, shownStart)
            let upper = min(range.upperBound + shift, shownEnd)
            return lower < upper ? lower ..< upper : nil
        }
    }
}
