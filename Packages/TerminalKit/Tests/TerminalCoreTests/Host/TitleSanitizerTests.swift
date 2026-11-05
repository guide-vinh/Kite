import TerminalCore
import Testing

/// `OSCTitleSanitizer` (TE-SEC-04, brief T7 round B item 1).
struct TitleSanitizerTests {
    @Test(arguments: [
        ("a\u{0}b\u{1B}c\u{7}d", "abcd"), // C0
        ("a\u{7F}b", "ab"), // DEL
        ("a\u{80}b\u{9B}c\u{9F}d", "abcd"), // C1
        ("a\u{061C}b\u{200E}c\u{200F}d", "abcd"),
        ("a\u{202A}b\u{202B}c\u{202C}d\u{202D}e\u{202E}f", "abcdef"),
        ("a\u{2066}b\u{2067}c\u{2068}d\u{2069}e", "abcde"),
    ])
    func removesControlsAndBidiControls(input: String, expected: String) {
        #expect(OSCTitleSanitizer.sanitize(input) == expected)
    }

    @Test func tabAndNewlineAreControlsAndRemovedBeforeCollapsing() {
        #expect(OSCTitleSanitizer.sanitize("a\tb\nc") == "abc")
    }

    @Test func collapsesWhitespaceRunsAndTrims() {
        #expect(OSCTitleSanitizer.sanitize("  a   b \u{00A0}\u{2003} c  ") == "a b c")
        #expect(OSCTitleSanitizer.sanitize("a\u{2028}\u{3000}b") == "a b")
    }

    @Test func onlyRemovedOrWhitespaceGivesEmpty() {
        #expect(OSCTitleSanitizer.sanitize(" \u{1B}\u{202E}\u{3000} ").isEmpty)
        #expect(OSCTitleSanitizer.sanitize("").isEmpty)
    }

    @Test func keepsOtherFormatCharactersAndText() {
        #expect(OSCTitleSanitizer.sanitize("Tiếng Việt — 中文 👩‍👩‍👧") == "Tiếng Việt — 中文 👩‍👩‍👧")
    }

    @Test func capsAtTheLimitInCharacters() {
        let long = String(repeating: "x", count: TerminalLimits.maxTitleLength + 10)
        #expect(OSCTitleSanitizer.sanitize(long).count == TerminalLimits.maxTitleLength)
    }

    @Test func capNeverSplitsAnNFDVietnameseCluster() {
        // "ế" as e + U+0302 + U+0301: one character of three scalars.
        let nfd = "e\u{302}\u{301}"
        let title = OSCTitleSanitizer.sanitize(String(repeating: nfd, count: TerminalLimits.maxTitleLength + 1))
        #expect(title.count == TerminalLimits.maxTitleLength)
        #expect(title.unicodeScalars.count == TerminalLimits.maxTitleLength * 3)
        #expect(title.unicodeScalars.last == "\u{301}")
    }

    @Test func capNeverSplitsAnEmojiZWJSequence() {
        let family = "👨‍👩‍👧‍👦"
        let input = String(repeating: "a", count: TerminalLimits.maxTitleLength - 1) + family + family
        let title = OSCTitleSanitizer.sanitize(input)
        #expect(title.count == TerminalLimits.maxTitleLength)
        #expect(title.hasSuffix(family))
        #expect(title.unicodeScalars.count == TerminalLimits.maxTitleLength - 1 + family.unicodeScalars.count)
    }

    @Test func capDropsASpaceLeftAtTheEnd() {
        let input = String(repeating: "a", count: TerminalLimits.maxTitleLength - 1) + " bcd"
        let title = OSCTitleSanitizer.sanitize(input)
        #expect(title == String(repeating: "a", count: TerminalLimits.maxTitleLength - 1))
    }
}
