import CoreKit
import Foundation
@testable import TerminalKit
import Testing

struct TerminalEnvironmentBuilderTests {
    private static let usLocale = Locale(identifier: "en_US")
    private static let present = POSIXLocaleAvailability { _ in true }
    private static let absent = POSIXLocaleAvailability { _ in false }

    private func build(
        _ variables: [String: String],
        overrides: [String: String] = [:],
        locale: Locale = usLocale,
        availability: POSIXLocaleAvailability = present
    ) -> [String: String] {
        TerminalEnvironmentBuilder.variables(
            shellVariables: variables, overrides: overrides, locale: locale, localeAvailability: availability
        )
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

    /// The locale, and the `LANG` it gives when macOS has that locale (`nil`: never a `LANG`).
    @Test(arguments: [
        ("vi_VN", "vi_VN.UTF-8"), ("vi", nil), ("en_VN", "en_VN.UTF-8"), ("en_US", "en_US.UTF-8"),
        ("en_001", nil), ("zh_Hans_CN", "zh_CN.UTF-8"),
    ] as [(String, String?)])
    func derivesLangOnlyWhenTheLocaleIsInstalled(identifier: String, lang: String?) {
        let locale = Locale(identifier: identifier)
        let present = build([:], locale: locale, availability: Self.present)
        #expect(present["LANG"] == lang)
        #expect(present["LC_CTYPE"] == (lang == nil ? "UTF-8" : nil))
        let absent = build([:], locale: locale, availability: Self.absent)
        #expect(absent["LANG"] == nil)
        #expect(absent["LC_CTYPE"] == "UTF-8")
    }

    @Test func absentLocaleKeepsTheUsersCharacterType() {
        let result = build(["LC_CTYPE": "en_GB.UTF-8"], locale: Locale(identifier: "vi_VN"), availability: Self.absent)
        #expect(result["LANG"] == nil)
        #expect(result["LC_CTYPE"] == "en_GB.UTF-8")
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
            locale: Self.usLocale,
            localeAvailability: Self.present
        )
        #expect(entries == ["A=x=y", "B=2", "COLORTERM=truecolor", "LANG=en_US.UTF-8", "TERM=xterm-256color"])
    }
}
