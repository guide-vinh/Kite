import Foundation
@testable import Kite
import Testing

/// The New Tab button's tooltip names the New Terminal Tab shortcut of the current keymap, in both languages.
struct NewTabHelpTextTests {
    private let english = Locale(identifier: "en_US")
    private let vietnamese = Locale(identifier: "vi_VN")

    @Test(arguments: KeymapPreset.allCases)
    func englishTooltipContainsTheKeymapShortcut(preset: KeymapPreset) throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let keymap = ShortcutRegistry.keymap(for: preset)
        let shortcut = try #require(keymap.shortcut(for: .newTerminalTab)).displayText(bundle: bundle, locale: english)
        let text = NewTabHelpText.text(keymap: keymap, bundle: bundle, locale: english)
        #expect(text.contains(shortcut))
        #expect(text == "New Tab (\(shortcut))")
        #expect(text == "New Tab (⌘T)")
    }

    @Test func vietnameseTooltipIsTranslated() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        let shortcut = try #require(keymap.shortcut(for: .newTerminalTab))
            .displayText(bundle: bundle, locale: vietnamese)
        #expect(NewTabHelpText.text(keymap: keymap, bundle: bundle, locale: vietnamese) == "Tab mới (\(shortcut))")
    }

    /// An unbound New Terminal Tab (no preset does that today) reads just "New Tab".
    @Test func unboundShortcutReadsTheTitleOnly() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let keymap = Keymap(preset: .jetBrains, bindings: [])
        #expect(NewTabHelpText.text(keymap: keymap, bundle: bundle, locale: english) == "New Tab")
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
