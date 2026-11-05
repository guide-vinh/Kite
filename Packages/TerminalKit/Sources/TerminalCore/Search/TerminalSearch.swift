import Foundation

/// Find over the scrollback and the screen (brief T12 A4, TE-IN-12, ADR 0031 D7). Pure and synchronous: callers run
/// it off the main thread on a `TerminalBufferReader` snapshot.
///
/// - Literal text, no regex. Matching runs over logical lines (rows joined by soft wraps), so a match across a wrap
///   is found and maps back to the cells of both rows; wrap padding and wide tails are skipped.
/// - One character of the query (a Swift grapheme cluster) matches one cell: a wide character or a cluster is one
///   character. Both sides are compared in NFC; case-insensitive matching lowercases but keeps diacritics.
/// - Trailing blanks at the end of a logical line are not text and never match (like copy).
/// - Matches are non-overlapping, leftmost first, in reading order (scrollback, then screen). On the alternate
///   screen only its rows are searched (`TerminalBufferReader.lineRange`).
/// - At most `cap` matches; one more sets `isTruncated` and stops. `shouldContinue` is checked before every row
///   (so at least once per logical line); when it returns false the search stops with `isCancelled`.
/// - An empty query finds nothing.
public enum TerminalSearch {
    public static func search(
        query: String,
        options: TerminalSearchOptions = TerminalSearchOptions(),
        in reader: TerminalBufferReader,
        cap: Int = TerminalLimits.maxFindMatches,
        shouldContinue: () -> Bool = { true }
    ) -> TerminalSearchResult {
        var folder = TerminalSearchFolder(caseSensitive: options.caseSensitive)
        let keys = folder.keys(of: query)
        guard !keys.isEmpty else {
            return .empty
        }
        var matcher = TerminalSearchMatcher(query: keys)
        var matches: [TerminalSearchMatch] = []
        var continuesLine = false
        for number in reader.lineRange {
            guard shouldContinue() else {
                return TerminalSearchResult(matches: matches, isTruncated: false, isCancelled: true)
            }
            if !continuesLine {
                matcher.startLogicalLine()
            }
            continuesLine = reader.line(number)?.isSoftWrapped ?? false
            for cell in reader.textCells(ofLine: number) {
                guard let match = matcher.feed(cell, key: folder.key(of: cell.scalars)) else {
                    continue
                }
                guard matches.count < max(cap, 0) else {
                    return TerminalSearchResult(matches: matches, isTruncated: true)
                }
                matches.append(match)
            }
        }
        return TerminalSearchResult(matches: matches, isTruncated: false)
    }
}
