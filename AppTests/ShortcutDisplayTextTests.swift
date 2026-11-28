import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The shortcut hint text (Welcome "⌘O", Settings → Keymap), read from an explicit language table and locale.
struct ShortcutDisplayTextTests {
    private let english = Locale(identifier: "en_US")
    private let classic = ShortcutRegistry.keymap(for: .kiteClassic)
    private let jetBrains = ShortcutRegistry.keymap(for: .jetBrains)

    @Test func openFolderReadsCommandO() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let text = classic.shortcut(for: .openFolder)?.displayText(bundle: bundle, locale: english)
        #expect(text == "⌘O")
    }

    @Test func moveToTrashReadsCommandDelete() throws {
        for language in ["en", "vi"] {
            let bundle = try LocalizationBundle.bundle(for: language)
            let text = classic.shortcut(for: .moveToTrash)?.displayText(bundle: bundle, locale: english)
            #expect(text == "⌘⌫")
        }
    }

    @Test func renameReadsReturnGlyph() throws {
        for language in ["en", "vi"] {
            let bundle = try LocalizationBundle.bundle(for: language)
            let text = classic.shortcut(for: .renameItem)?.displayText(bundle: bundle, locale: english)
            #expect(text == "↩")
        }
    }

    /// Function keys, arrows and Tab read as menus show them, in both languages.
    @Test(arguments: [
        (ShortcutAction.showTerminalToolWindow, "⌥F12"),
        (.renameItem, "⇧F6"),
        (.moveLineUp, "⌥⇧↑"),
        (.moveLineDown, "⌥⇧↓"),
        (.selectPreviousTabAlternate, "⌃⇧⇥"),
        (.codeFontBigger, "⌃⇧="),
        (.moveToTrashAlternate, "⌫"),
        (.quickOpen, "⇧⌘O"),
    ])
    func jetBrainsKeysRead(action: ShortcutAction, expected: String) throws {
        for language in ["en", "vi"] {
            let bundle = try LocalizationBundle.bundle(for: language)
            #expect(jetBrains.shortcut(for: action)?.displayText(bundle: bundle, locale: english) == expected)
        }
    }

    @Test func classicTerminalToolWindowReadsControlBacktick() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let text = classic.shortcut(for: .showTerminalToolWindow)?.displayText(bundle: bundle, locale: english)
        #expect(text == "⌃backtick")
    }

    /// The branch popup footer's Branches cap names the ` key in both languages and presets, as esc is named, instead
    /// of drawing its faint tick glyph (VINITS).
    @Test(arguments: ["en", "vi"], KeymapPreset.allCases)
    func branchesCapNamesTheGraveKey(language: String, preset: KeymapPreset) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let branches = try #require(ShortcutRegistry.keymap(for: preset).shortcut(for: .branches))
        let hint = PopupFooterHint(keys: [branches], title: Text(verbatim: "Branches"))
        let cap = hint.keyCapText(bundle: bundle, locale: Locale(identifier: language))
        #expect(cap == "⌃⇧backtick")
        #expect(!cap.contains("`"))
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

    @Test func menuKeyEquivalentIsTheKeyCharacter() {
        let f12 = Shortcut(key: ShortcutRegistry.functionKey12, modifiers: [.option])
        #expect(f12.menuKeyEquivalent.unicodeScalars.first?.value == UInt32(NSF12FunctionKey))
        #expect(Shortcut(key: "o", modifiers: [.command]).menuKeyEquivalent == "o")
    }
}
