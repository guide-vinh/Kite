import Foundation

/// Finds where a Find in Files query matches inside one line, as UTF-16 ranges. Pure.
///
/// The query is compiled into an ICU (`NSRegularExpression`) pattern: a fixed string is escaped, a regex is used as
/// written, whole word wraps it in look-arounds that forbid a letter, combining mark (a decomposed letter continues),
/// digit or `_` on either side, and the match is
/// case-insensitive unless `isCaseSensitive`. In a repository the search itself is done by `git grep -E` (POSIX
/// extended); this type then only computes the highlight, so a regex git accepts but ICU reads differently highlights
/// from git's `--column` instead (`fallbackRange`).
public struct LineMatchLocator: @unchecked Sendable {
    /// `NSRegularExpression` is immutable and documented as safe to use from several threads; it is not annotated
    /// `Sendable` in the SDK, hence `@unchecked`.
    private let expression: NSRegularExpression

    /// - Throws: `.invalidPattern` when the pattern is empty or ICU cannot compile it.
    public init(_ query: ContentSearchQuery) throws(SearchError) {
        guard !query.pattern.isEmpty else { throw .invalidPattern }
        var source = query.isRegex ? query.pattern : NSRegularExpression.escapedPattern(for: query.pattern)
        if query.isWholeWord {
            source = "(?<![\\p{L}\\p{M}\\p{N}_])(?:\(source))(?![\\p{L}\\p{M}\\p{N}_])"
        }
        var options: NSRegularExpression.Options = [.anchorsMatchLines]
        if !query.isCaseSensitive {
            options.insert(.caseInsensitive)
        }
        do {
            expression = try NSRegularExpression(pattern: source, options: options)
        } catch {
            throw .invalidPattern
        }
    }

    /// Every non-empty match in `line`, ascending, as UTF-16 offset ranges.
    public func ranges(in line: String) -> [Range<Int>] {
        let text = line as NSString
        let all = NSRange(location: 0, length: text.length)
        return expression.matches(in: line, range: all).compactMap { match in
            let range = match.range
            guard range.location != NSNotFound, range.length > 0 else { return nil }
            return range.location ..< range.location + range.length
        }
    }

    /// `true` when the pattern matches anywhere in `text` (a quick test of a whole file before splitting it into
    /// lines; a pattern that spans a line break can pass here and still match no single line).
    public func matchesAnywhere(in text: String) -> Bool {
        let all = NSRange(location: 0, length: (text as NSString).length)
        return expression.firstMatch(in: text, range: all) != nil
    }

    /// The highlight when only git's `--column` is known: from that 1-based **byte** column to the end of the word
    /// there (just that character when it is not a letter, digit or `_`), in UTF-16 offsets. `nil` when the column lies
    /// outside the line.
    public static func fallbackRange(in line: String, byteColumn: Int) -> Range<Int>? {
        let utf8 = Array(line.utf8)
        guard byteColumn >= 1, byteColumn <= utf8.count else { return nil }
        let start = String(decoding: utf8.prefix(byteColumn - 1), as: UTF8.self).utf16.count
        let units = Array(line.utf16)
        guard start < units.count else { return nil }
        var end = start + 1
        while isWordUnit(units[start]), end < units.count, isWordUnit(units[end]) {
            end += 1
        }
        return start ..< end
    }

    private static func isWordUnit(_ unit: UInt16) -> Bool {
        guard let scalar = Unicode.Scalar(unit) else { return false }
        return scalar == "_" || scalar.properties.isAlphabetic || scalar.properties.numericType != nil
    }
}
