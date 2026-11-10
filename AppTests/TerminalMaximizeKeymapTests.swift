import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Maximize Terminal's key (brief 42 A item 4): JetBrains ⇧⌘' (IntelliJ's Maximize Tool Window), Kite classic ⇧⌘↩; a
/// global key bound in every preset, shared with no other binding, and listed in Settings → Keymap in both languages.
struct TerminalMaximizeKeymapTests {
    @Test func eachPresetBindsItsKey() {
        let expected: [KeymapPreset: Shortcut] = [
            .jetBrains: Shortcut(key: "'", modifiers: [.command, .shift]),
            .kiteClassic: Shortcut(key: KeyEquivalent.return.character, modifiers: [.command, .shift]),
        ]
        for preset in KeymapPreset.allCases {
            let keymap = ShortcutRegistry.keymap(for: preset)
            #expect(keymap.shortcut(for: .toggleMaximizeTerminal) == expected[preset], "\(preset)")
            #expect(ShortcutRegistry.context(of: .toggleMaximizeTerminal) == .global)
        }
    }

    @Test(arguments: KeymapPreset.allCases)
    func itsKeyIsSharedWithNoOtherBinding(preset: KeymapPreset) throws {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let key = try #require(keymap.shortcut(for: .toggleMaximizeTerminal))
        #expect(keymap.bindings.filter { $0.shortcut == key }.map(\.action) == [.toggleMaximizeTerminal])
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(key))
        #expect(keymap.conflicts().isEmpty, "\(preset): \(keymap.conflicts())")
    }

    @Test(arguments: KeymapPreset.allCases)
    func settingsKeymapListsItInBothLanguages(preset: KeymapPreset) throws {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let titles = ["en": "Maximize Terminal", "vi": "Phóng to Terminal"]
        for (language, title) in titles {
            let bundle = try LocalizationBundle.bundle(for: language)
            let rows = KeymapTable.rows(for: keymap, bundle: bundle)
            let row = try #require(rows.first { $0.kind == .action(.toggleMaximizeTerminal) })
            #expect(row.title == title, "\(preset) \(language)")
            #expect(!row.isUnbound)
            #expect(row.shortcutText == (preset == .jetBrains ? "⇧⌘'" : "⇧⌘↩"), "\(preset) \(language)")
        }
    }
}
