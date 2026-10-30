import CoreKit

/// How one Find in Files query is given to `git grep` and highlighted afterwards. Pure.
///
/// - Regex: `-E` (POSIX extended), `-i` when case-insensitive (ASCII-only folding under `LC_ALL=C`, documented in
///   FR-SEARCH-05 and the regex toggle's help). Unchanged by the Unicode rewrite.
/// - Literal, case-sensitive or ASCII-only: `-F`, plus `-i` when case-insensitive.
/// - Literal, case-insensitive, with a non-ASCII character: `-E` with `CaseInsensitiveLiteral`'s rewrite and no `-i`;
///   the highlight uses the same rewritten pattern (valid ICU), case-sensitively.
///
/// `-w` is passed in every case. Under `LC_ALL=C` git's word characters are ASCII letters, digits and `_`, and every
/// byte of a non-ASCII character is a non-word byte, so git also accepts a match right after or before a non-ASCII
/// letter (`ăđường`). Every Unicode whole-word match is still among git's, so for a rewritten query the record is kept
/// only when `LineMatchLocator` (Unicode word boundaries) finds a range in it (`requiresLocatorMatch`).
struct GitGrepPattern: Equatable {
    static let fixedStringsOption = "-F"
    static let extendedRegexOption = "-E"
    static let ignoreCaseOption = "-i"
    static let wholeWordOption = "-w"

    /// The options before `-e`.
    let options: [String]
    /// The pattern after `-e`.
    let pattern: String
    /// What `LineMatchLocator` highlights with.
    let locatorQuery: ContentSearchQuery
    /// A record whose line the locator finds no range in is dropped (it is not a match by Unicode rules).
    let requiresLocatorMatch: Bool

    init(_ query: ContentSearchQuery) {
        let rewrites = CaseInsensitiveLiteral.applies(
            to: query.pattern, isRegex: query.isRegex, isCaseSensitive: query.isCaseSensitive
        )
        var options: [String]
        if rewrites {
            pattern = CaseInsensitiveLiteral.extendedPattern(for: query.pattern)
            options = [Self.extendedRegexOption]
            var highlight = query
            highlight.pattern = pattern
            highlight.isRegex = true
            highlight.isCaseSensitive = true
            locatorQuery = highlight
        } else {
            pattern = query.pattern
            options = [query.isRegex ? Self.extendedRegexOption : Self.fixedStringsOption]
            if !query.isCaseSensitive {
                options.append(Self.ignoreCaseOption)
            }
            locatorQuery = query
        }
        if query.isWholeWord {
            options.append(Self.wholeWordOption)
        }
        self.options = options
        requiresLocatorMatch = rewrites && query.isWholeWord
    }
}
