import Foundation

/// Rewrites a literal query into a POSIX extended regular expression that matches it case-insensitively, for
/// `git grep` under `LC_ALL=C` (CLAUDE.md §5), where `-i` folds ASCII only. Pure.
///
/// Each `Character` of the literal becomes the set of its case variants: the closure of Swift's `lowercased()` and
/// `uppercased()` (so `ς` gives `ς Σ σ`, and `ß` gives `ß SS ss`), each also in NFC and NFD, so text stored in either
/// normalization form matches. A variant is written scalar by scalar: an ASCII letter as `[aA]`, an ERE metacharacter
/// escaped with `\`, any other scalar as itself. Several variants become an alternation group `(đ|Đ)`; one stays bare.
///
/// Alternation, not bracket classes: under `LC_ALL=C` a bracket class is byte-wise, so `[đĐ]` matches one byte of
/// the two-byte sequences, never the character (`GitGrepUnicodeCaseTests.bracketClassesFailUnderTheCLocale`).
/// The result is also a valid ICU pattern with the same meaning, so the highlight is computed from it.
///
/// Limits: text mixing forms inside one character (partly composed, e.g. `ơ` + combining grave) is not matched; `ß`
/// does not match the rare capital `ẞ` (U+1E9E), which Swift does not reach from `ß` (a query `ẞ` matches all).
enum CaseInsensitiveLiteral {
    /// Escaped with a backslash; each escape is valid in both POSIX ERE (as git uses it) and ICU.
    static let metacharacters: Set<Unicode.Scalar> = [
        ".", "[", "]", "\\", "(", ")", "{", "}", "*", "+", "?", "|", "^", "$",
    ]
    static let escape = "\\"
    static let groupStart = "("
    static let groupEnd = ")"
    static let alternative = "|"

    /// `true` for a literal, case-insensitive query with a non-ASCII scalar: `-F -i` would miss its other cases.
    static func applies(to pattern: String, isRegex: Bool, isCaseSensitive: Bool) -> Bool {
        !isRegex && !isCaseSensitive && pattern.unicodeScalars.contains { !$0.isASCII }
    }

    static func extendedPattern(for literal: String) -> String {
        literal.map(alternation(for:)).joined()
    }

    /// The written variants of `character`, each once (compared by bytes: Swift's `==` treats NFC and NFD as equal).
    static func alternation(for character: Character) -> String {
        var written: [String] = []
        var seen: Set<[UInt8]> = []
        for variant in variants(of: character) {
            let text = write(variant)
            if seen.insert(Array(text.utf8)).inserted {
                written.append(text)
            }
        }
        guard written.count > 1 else { return written.first ?? "" }
        return groupStart + written.joined(separator: alternative) + groupEnd
    }

    /// The case closure of `character`: every variant as produced, then in NFC, then in NFD; unique by bytes.
    static func variants(of character: Character) -> [String] {
        var cases: [String] = []
        var seen: Set<[UInt8]> = []
        var queue = [String(character)]
        while !queue.isEmpty {
            let variant = queue.removeFirst()
            guard seen.insert(Array(variant.utf8)).inserted else { continue }
            cases.append(variant)
            queue.append(variant.lowercased())
            queue.append(variant.uppercased())
        }
        let normalized = cases.map(\.precomposedStringWithCanonicalMapping)
            + cases.map(\.decomposedStringWithCanonicalMapping)
        var forms = cases
        for form in normalized where seen.insert(Array(form.utf8)).inserted {
            forms.append(form)
        }
        return forms
    }

    private static func write(_ variant: String) -> String {
        var text = ""
        for scalar in variant.unicodeScalars {
            if scalar.isASCII, scalar.properties.isAlphabetic {
                let character = Character(scalar)
                text += "[\(character.lowercased())\(character.uppercased())]"
            } else if metacharacters.contains(scalar) {
                text += escape + String(scalar)
            } else {
                text.unicodeScalars.append(scalar)
            }
        }
        return text
    }
}
