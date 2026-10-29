import Foundation
@testable import TerminalKit
import Testing

struct TerminalEnvironmentBuilderTests {
    private static let usLocale = Locale(identifier: "en_US")

    private func build(
        _ variables: [String: String],
        overrides: [String: String] = [:],
        locale: Locale = usLocale
    ) -> [String: String] {
        TerminalEnvironmentBuilder.variables(shellVariables: variables, overrides: overrides, locale: locale)
    }

    @Test func addsTermAndColorTermOverridingCapturedValues() {
        let result = build(["TERM": "dumb", "COLORTERM": "no"])
        #expect(result["TERM"] == "xterm-256color")
        #expect(result["COLORTERM"] == "truecolor")
    }

    @Test func preservesEveryCapturedVariable() {
        let captured = ["PATH": "/a:/b", "NVM_DIR": "x", "EMPTY": "", "WITH=EQUALS": "v=1"]
        let result = build(captured)
        for (key, value) in captured {
            #expect(result[key] == value)
        }
    }

    @Test func overridesWinOverEverythingIncludingTerm() {
        let result = build(
            ["HOME": "captured", "LANG": "captured"],
            overrides: ["HOME": "override", "TERM": "vt100", "LANG": "C"]
        )
        #expect(result["HOME"] == "override")
        #expect(result["TERM"] == "vt100")
        #expect(result["LANG"] == "C")
    }

    @Test func derivesLangFromLocaleWhenMissing() {
        let result = build([:], locale: Locale(identifier: "vi_VN"))
        #expect(result["LANG"] == "vi_VN.UTF-8")
        #expect(result["LC_CTYPE"] == nil)
    }

    @Test func keepsLangWhenPresent() {
        let result = build(["LANG": "de_DE.ISO8859-1"], locale: Locale(identifier: "vi_VN"))
        #expect(result["LANG"] == "de_DE.ISO8859-1")
    }

    @Test func regionlessLocaleSetsCharacterTypeOnly() {
        let result = build([:], locale: Locale(identifier: "vi"))
        #expect(result["LANG"] == nil)
        #expect(result["LC_CTYPE"] == "UTF-8")
    }

    @Test func regionlessLocaleKeepsExistingCharacterType() {
        let result = build(["LC_CTYPE": "en_GB.UTF-8"], locale: Locale(identifier: "vi"))
        #expect(result["LANG"] == nil)
        #expect(result["LC_CTYPE"] == "en_GB.UTF-8")
    }

    @Test func nonISORegionIsNotUsedForLang() {
        let result = build([:], locale: Locale(identifier: "en_001"))
        #expect(result["LANG"] == nil)
        #expect(result["LC_CTYPE"] == "UTF-8")
    }

    @Test func entriesAreSortedKeyValuePairs() {
        let entries = TerminalEnvironmentBuilder.entries(
            shellVariables: ["B": "2", "A": "x=y"],
            overrides: [:],
            locale: Self.usLocale
        )
        #expect(entries == ["A=x=y", "B=2", "COLORTERM=truecolor", "LANG=en_US.UTF-8", "TERM=xterm-256color"])
    }
}
