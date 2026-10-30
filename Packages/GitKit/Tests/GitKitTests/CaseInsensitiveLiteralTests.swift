import CoreKit
@testable import GitKit
import Testing

/// `CaseInsensitiveLiteral` and `GitGrepPattern`: the rewrite of Unicode case-insensitive literals. Pure.
/// Patterns are compared by UTF-8 bytes: Swift's `==` treats NFC and NFD spellings as equal.
struct CaseInsensitiveLiteralTests {
    private func pattern(_ literal: String) -> [UInt8] {
        Array(CaseInsensitiveLiteral.extendedPattern(for: literal).utf8)
    }

    private func bytes(_ text: String) -> [UInt8] {
        Array(text.utf8)
    }

    @Test func vietnameseLettersBecomeAlternationsWithTheirNFDForms() {
        #expect(pattern("đường") == bytes("(đ|Đ)(ư|Ư|[uU]\u{31B})(ờ|Ờ|[oO]\u{31B}\u{300})[nN][gG]"))
    }

    @Test func metacharactersAreEscapedAndASCIILettersBracketed() {
        #expect(pattern("a.b(ö)*") == bytes("[aA]\\.[bB]\\((ö|Ö|[oO]\u{308})\\)\\*"))
        #expect(pattern("é[]{}+?|^$\\ -1") == bytes("(é|É|[eE]\u{301})\\[\\]\\{\\}\\+\\?\\|\\^\\$\\\\ -1"))
    }

    /// `ß` uppercases to `SS`; the closure adds `ss`, and ASCII letters are bracketed, so every spelling of "ss"
    /// matches — as the folder search (ICU full case folding) does. `ẞ` (U+1E9E) is not reached from `ß`.
    @Test func sharpSMatchesEverySpellingOfDoubleS() {
        #expect(pattern("ß") == bytes("(ß|[sS][sS])"))
        #expect(pattern("ẞ") == bytes("(ẞ|ß|[sS][sS])"))
        #expect(pattern("ς") == bytes("(ς|Σ|σ)"))
    }

    /// An NFD query character gives the same alternatives (its NFC form is added).
    @Test func decomposedQueryCharacterAlsoMatchesTheComposedForm() {
        let decomposed = "e\u{301}"
        #expect(pattern(decomposed) == bytes("([eE]\u{301}|é|É)"))
    }

    /// Variants equal under Swift's canonical `==` but different in bytes are all kept.
    @Test func variantsAreDistinctByBytes() {
        let variants = CaseInsensitiveLiteral.variants(of: "é")
        #expect(variants.map { Array($0.unicodeScalars) } == [["é"], ["É"], ["e", "\u{301}"], ["E", "\u{301}"]])
    }

    @Test func onlyLiteralCaseInsensitiveNonASCIIQueriesAreRewritten() {
        #expect(CaseInsensitiveLiteral.applies(to: "đường", isRegex: false, isCaseSensitive: false))
        #expect(!CaseInsensitiveLiteral.applies(to: "duong", isRegex: false, isCaseSensitive: false))
        #expect(!CaseInsensitiveLiteral.applies(to: "đường", isRegex: true, isCaseSensitive: false))
        #expect(!CaseInsensitiveLiteral.applies(to: "đường", isRegex: false, isCaseSensitive: true))
    }

    @Test func patternOptionsForEachMode() {
        let rewritten = GitGrepPattern(ContentSearchQuery(pattern: "Ü", isWholeWord: true))
        let ascii = GitGrepPattern(ContentSearchQuery(pattern: "u", isWholeWord: true))
        let regex = GitGrepPattern(ContentSearchQuery(pattern: "ü+", isRegex: true))
        let sensitive = GitGrepPattern(ContentSearchQuery(pattern: "ü", isCaseSensitive: true))

        #expect(rewritten.options == ["-E", "-w"])
        #expect(bytes(rewritten.pattern) == bytes("(Ü|ü|[uU]\u{308})"))
        #expect(rewritten.locatorQuery == ContentSearchQuery(
            pattern: "(Ü|ü|[uU]\u{308})", isCaseSensitive: true, isWholeWord: true, isRegex: true
        ))
        #expect(rewritten.requiresLocatorMatch)
        #expect(ascii.options == ["-F", "-i", "-w"])
        #expect(!ascii.requiresLocatorMatch)
        #expect(regex.options == ["-E", "-i"])
        #expect(regex.pattern == "ü+")
        #expect(sensitive.options == ["-F"])
        #expect(sensitive.locatorQuery == ContentSearchQuery(pattern: "ü", isCaseSensitive: true))
    }
}
