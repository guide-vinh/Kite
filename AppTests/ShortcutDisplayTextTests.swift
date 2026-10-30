import Foundation
@testable import Kite
import Testing

/// The shortcut hint text (Welcome "⌘O"), read from an explicit language table and locale.
struct ShortcutDisplayTextTests {
    private let english = Locale(identifier: "en_US")

    @Test func openFolderReadsCommandO() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let text = ShortcutRegistry.shortcut(for: .openFolder).displayText(bundle: bundle, locale: english)
        #expect(text == "⌘O")
    }

    @Test func moveToTrashReadsCommandDelete() throws {
        for language in ["en", "vi"] {
            let bundle = try LocalizationBundle.bundle(for: language)
            let text = ShortcutRegistry.shortcut(for: .moveToTrash).displayText(bundle: bundle, locale: english)
            #expect(text == "⌘⌫")
        }
    }

    @Test func renameReadsReturnGlyph() throws {
        for language in ["en", "vi"] {
            let bundle = try LocalizationBundle.bundle(for: language)
            let text = ShortcutRegistry.shortcut(for: .renameItem).displayText(bundle: bundle, locale: english)
            #expect(text == "↩")
        }
    }

    @Test func modifiersFollowTheMenuOrder() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let shortcut = Shortcut(key: "t", modifiers: [.command, .shift, .option, .control])
        #expect(shortcut.displayText(bundle: bundle, locale: english) == "⌃⌥⇧⌘T")
    }

    @Test func everyModifierHasAGlyphInBothLanguages() throws {
        for language in ["en", "vi"] {
            let bundle = try LocalizationBundle.bundle(for: language)
            let glyphs = ShortcutModifier.allCases.map { $0.glyph(bundle: bundle, locale: english) }
            #expect(Set(glyphs).count == ShortcutModifier.allCases.count)
            #expect(glyphs.allSatisfy { $0.count == 1 })
        }
    }

    @Test func displayOrderListsEveryModifierOnce() {
        #expect(Set(ShortcutModifier.displayOrder) == Set(ShortcutModifier.allCases))
        #expect(ShortcutModifier.displayOrder.count == ShortcutModifier.allCases.count)
    }
}
