@testable import TerminalKit
import Testing

struct TerminalTitleSanitizerTests {
    @Test(arguments: ["zsh", "vim main.swift", "~/Projects/kite — git log", ""])
    func plainTitleIsUnchanged(title: String) {
        #expect(TerminalTitleSanitizer.sanitize(title) == title)
    }

    @Test(arguments: [
        ("a\u{1B}b", "ab"), // ESC
        ("a\u{07}b", "ab"), // BEL
        ("a\u{00}b", "ab"), // NUL
        ("a\rb", "ab"), // CR
        ("a\nb", "ab"), // LF
        ("a\tb", "ab"), // TAB
        ("a\u{7F}b", "ab"), // DEL
        ("a\u{9B}31mb", "a31mb"), // C1 CSI
        ("a\u{85}b", "ab"), // C1 NEL
        ("\u{1B}]0;nested\u{07}", "]0;nested"),
    ])
    func controlCharactersAreRemoved(input: String, expected: String) {
        #expect(TerminalTitleSanitizer.sanitize(input) == expected)
    }

    @Test(arguments: [
        "\u{202A}", "\u{202B}", "\u{202C}", "\u{202D}", "\u{202E}",
        "\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}",
        "\u{200E}", "\u{200F}", "\u{061C}",
    ])
    func bidiControlsAreRemoved(control: String) {
        #expect(TerminalTitleSanitizer.sanitize("safe" + control + "txt.exe") == "safetxt.exe")
    }

    @Test(arguments: ["🚀 deploy", "👩‍💻 dev", "🇻🇳", "Tiếng Việt có dấu", "日本語のタイトル", "中文标题", "한국어"])
    func printableUnicodeIsKept(title: String) {
        #expect(TerminalTitleSanitizer.sanitize(title) == title)
    }

    @Test func titleIsCappedAtExactlyTheLimit() {
        let atLimit = String(repeating: "a", count: TerminalKitLimits.maxTitleLength)
        #expect(TerminalTitleSanitizer.sanitize(atLimit) == atLimit)
        let longer = atLimit + "bcd"
        #expect(TerminalTitleSanitizer.sanitize(longer) == atLimit)
    }

    @Test func graphemeClusterAtTheBoundaryIsNotSplit() {
        let family = "👨‍👩‍👧‍👦" // 7 scalars, 1 character
        let accented = "e\u{0301}" // 2 scalars, 1 character
        let filler = String(repeating: "a", count: TerminalKitLimits.maxTitleLength - 1)
        let familyResult = TerminalTitleSanitizer.sanitize(filler + family + "tail")
        #expect(familyResult == filler + family)
        #expect(familyResult.count == TerminalKitLimits.maxTitleLength)
        let accentResult = TerminalTitleSanitizer.sanitize(filler + accented + "tail")
        #expect(accentResult == filler + accented)
        #expect(accentResult.unicodeScalars.last == "\u{0301}")
    }

    @Test func controlsAreRemovedBeforeCapping() {
        let controls = String(repeating: "\u{07}", count: TerminalKitLimits.maxTitleLength)
        #expect(TerminalTitleSanitizer.sanitize(controls + "title") == "title")
    }

    @Test(arguments: ["\u{1B}\u{07}\u{00}\r\n\t\u{7F}\u{9B}", "\u{202E}\u{2066}", "\n"])
    func allControlInputBecomesEmpty(title: String) {
        #expect(TerminalTitleSanitizer.sanitize(title).isEmpty)
    }
}
