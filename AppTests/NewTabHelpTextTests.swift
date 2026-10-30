import Foundation
@testable import Kite
import Testing

/// The New Tab button's tooltip names the ⌘T shortcut from `ShortcutRegistry`, in both languages.
struct NewTabHelpTextTests {
    private let english = Locale(identifier: "en_US")
    private let vietnamese = Locale(identifier: "vi_VN")

    @Test func englishTooltipContainsTheRegisteredShortcut() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let shortcut = ShortcutRegistry.shortcut(for: .newTerminalTab).displayText(bundle: bundle, locale: english)
        let text = NewTabHelpText.text(bundle: bundle, locale: english)
        #expect(text.contains(shortcut))
        #expect(text == "New Tab (\(shortcut))")
        #expect(text == "New Tab (⌘T)")
    }

    @Test func vietnameseTooltipIsTranslated() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let shortcut = ShortcutRegistry.shortcut(for: .newTerminalTab).displayText(bundle: bundle, locale: vietnamese)
        #expect(NewTabHelpText.text(bundle: bundle, locale: vietnamese) == "Tab mới (\(shortcut))")
    }

    @Test func catalogHasBothLanguagesWithTheArgument() throws {
        for language in ["en", "vi"] {
            let path = try #require(Bundle.main.path(
                forResource: "Terminal",
                ofType: "strings",
                inDirectory: nil,
                forLocalization: language
            ))
            let strings = try #require(NSDictionary(contentsOfFile: path) as? [String: String])
            let value = try #require(strings["terminal.newTab.help"])
            #expect(value.contains("%@"))
        }
    }
}
