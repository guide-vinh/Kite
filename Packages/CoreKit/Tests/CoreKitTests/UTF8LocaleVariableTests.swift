import CoreKit
import Foundation
import Testing

struct UTF8LocaleVariableTests {
    private static let present = POSIXLocaleAvailability { _ in true }
    private static let absent = POSIXLocaleAvailability { _ in false }

    /// The locale, and the `LANG` it gives when macOS has that locale (`nil`: never a `LANG`).
    @Test(arguments: [
        ("vi_VN", "vi_VN.UTF-8"),
        ("vi", nil),
        ("en_VN", "en_VN.UTF-8"),
        ("en_US", "en_US.UTF-8"),
        ("en_001", nil),
        ("es_419", nil),
        ("zh_Hans_CN", "zh_CN.UTF-8"),
        ("sr_Latn_RS", "sr_RS.UTF-8"),
    ] as [(String, String?)])
    func resolvesWithTheLocalePresentAndAbsent(identifier: String, lang: String?) {
        let locale = Locale(identifier: identifier)
        let expectedPresent = lang.map { UTF8LocaleVariable(key: UTF8LocaleVariable.langKey, value: $0) }
        #expect(UTF8LocaleVariable.resolve(for: locale, availability: Self.present)
            == expectedPresent ?? UTF8LocaleVariable.fallback)
        #expect(UTF8LocaleVariable.resolve(for: locale, availability: Self.absent) == UTF8LocaleVariable.fallback)
    }

    @Test func fallbackIsCharacterTypeUTF8AndNeverLang() {
        #expect(UTF8LocaleVariable.fallback.key == "LC_CTYPE")
        #expect(UTF8LocaleVariable.fallback.value == "UTF-8")
    }

    @Test func asksAboutExactlyTheNameItWouldSend() {
        let availability = POSIXLocaleAvailability { $0 == "de_DE.UTF-8" }
        let variable = UTF8LocaleVariable.resolve(for: Locale(identifier: "de_DE"), availability: availability)
        #expect(variable == UTF8LocaleVariable(key: "LANG", value: "de_DE.UTF-8"))
    }

    @Test func aLocaleWithNoPosixNameIsNeverLookedUp() {
        let availability = POSIXLocaleAvailability { name in
            Issue.record("looked up \(name)")
            return true
        }
        #expect(UTF8LocaleVariable.resolve(for: Locale(identifier: "en_001"), availability: availability)
            == UTF8LocaleVariable.fallback)
    }

    /// The real check. Holds on any macOS: `en_US.UTF-8` is part of the sealed base system on every version, and
    /// `xx_XX` cannot exist, since `xx` is unassigned in ISO 639-1 and `XX` is reserved for private use in ISO 3166-1.
    @Test func liveCheckKnowsAnAlwaysPresentLocaleAndAnImpossibleOne() {
        let live = POSIXLocaleAvailability.live()
        #expect(live.isInstalled("en_US.UTF-8"))
        #expect(!live.isInstalled("xx_XX.UTF-8"))
    }

    /// `newlocale` reads an empty name as "take it from the environment", which must not count as installed.
    @Test func liveCheckRefusesAnEmptyName() {
        #expect(!POSIXLocaleAvailability.live().isInstalled(""))
    }
}
