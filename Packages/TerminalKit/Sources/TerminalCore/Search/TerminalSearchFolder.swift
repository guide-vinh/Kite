import Foundation

/// The comparison key of one character for find (brief T12 A4): canonical composition (NFC, so a decomposed `ă`
/// equals a precomposed one) and, when case-insensitive, lowercase. Diacritics are never removed.
///
/// A single ASCII scalar takes a fast path; other characters go through Foundation and are cached.
struct TerminalSearchFolder {
    /// Most non-ASCII keys cached per search; bounds the cache's memory in output with many distinct characters.
    private static let maxCachedKeys = 4096

    let caseSensitive: Bool
    private var cache: [[Unicode.Scalar]: [Unicode.Scalar]] = [:]

    init(caseSensitive: Bool) {
        self.caseSensitive = caseSensitive
    }

    /// The key of the character `scalars`.
    mutating func key(of scalars: [Unicode.Scalar]) -> [Unicode.Scalar] {
        if scalars.count == 1, let scalar = scalars.first, scalar.isASCII {
            return caseSensitive ? scalars : [scalar.asciiLowercased]
        }
        if let cached = cache[scalars] {
            return cached
        }
        var text = String(String.UnicodeScalarView(scalars))
        if !caseSensitive {
            text = text.lowercased()
        }
        let key = Array(text.precomposedStringWithCanonicalMapping.unicodeScalars)
        if cache.count < Self.maxCachedKeys {
            cache[scalars] = key
        }
        return key
    }

    /// The keys of `query`'s characters (Swift grapheme clusters, matched one per cell).
    mutating func keys(of query: String) -> [[Unicode.Scalar]] {
        query.map { key(of: Array(String($0).unicodeScalars)) }
    }
}
