import AppKit
import Foundation
@testable import Kite
import Testing

/// New AI Session as a command: its key in both presets, its Keymap row, the File menu item after New Terminal Tab, the
/// button's label and tooltip, and every new string in English and Vietnamese.
@MainActor
struct NewAISessionCommandTests {
    private static let shiftCommandT = Shortcut(key: "t", modifiers: [.command, .shift])

    private func items(in menu: NSMenu) -> [NSMenuItem] {
        menu.items.flatMap { item in [item] + (item.submenu.map(items(in:)) ?? []) }
    }

    /// ⇧⌘T in both presets, the same constant, with no duplicate and no reserved key among all bindings.
    @Test(arguments: KeymapPreset.allCases)
    func theShortcutIsBoundWithoutAConflict(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .newAISession) == ShortcutRegistry.newAISession)
        #expect(ShortcutRegistry.newAISession == Self.shiftCommandT)
        #expect(ShortcutRegistry.newAISession.displayText() == "⇧⌘T")
        #expect(keymap.bindings.filter { $0.shortcut == Self.shiftCommandT }.map(\.action) == [.newAISession])
        #expect(keymap.conflicts().isEmpty)
    }

    @Test(arguments: KeymapPreset.allCases)
    func itHasARowInTheKeymapTable(preset: KeymapPreset) throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let row = try #require(
            KeymapTable.rows(for: ShortcutRegistry.keymap(for: preset), bundle: bundle)
                .first { $0.kind == .action(.newAISession) }
        )
        #expect(row.title == "New AI Session")
        #expect(row.shortcutText == "⇧⌘T")
    }

    /// The hosted app's real main menu: the item is in File, right after New Terminal Tab, with its key.
    @Test func theMenuItemFollowsNewTerminalTab() async throws {
        let hasMenu = await waitUntil { NSApp.mainMenu.map { !items(in: $0).isEmpty } ?? false }
        try #require(hasMenu, "the hosted app has no main menu")
        let menu = try #require(NSApp.mainMenu)
        let newTab = try #require(items(in: menu).first {
            $0.keyEquivalent == "t" && $0.keyEquivalentModifierMask
                .intersection(.deviceIndependentFlagsMask) == .command
        })
        let parent = try #require(newTab.menu)
        let index = parent.index(of: newTab)
        try #require(index + 1 < parent.items.count)
        let aiSession = parent.items[index + 1]
        #expect(aiSession.title == String(localized: "terminal.menu.newAISession", table: "Terminal"))
        #expect(aiSession.keyEquivalent.lowercased() == "t")
        #expect(aiSession.keyEquivalentModifierMask.contains([.command, .shift]))
    }

    @Test(arguments: [("en", "New AI Session", "New AI Session (⇧⌘T)"), ("vi", "Phiên AI mới", "Phiên AI mới (⇧⌘T)")])
    func theButtonSaysWhatItDoes(language: String, label: String, tooltip: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        #expect(bundle.localizedString(forKey: "terminal.newAISession", value: nil, table: "Terminal") == label)
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        #expect(NewAISessionHelpText.text(keymap: keymap, bundle: bundle, locale: locale) == tooltip)
    }

    @Test func theNotFoundNoticeNamesTheToolInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let notice = AISessionNotice.toolNotFound(name: "kite-tool")
        #expect(notice.text(bundle: english) ==
            "“kite-tool” was not found in your login shell. Install it, or change the command in Settings → General.")
        #expect(notice.text(bundle: vietnamese) ==
            "Không tìm thấy “kite-tool” trong shell đăng nhập của bạn. Hãy cài đặt, hoặc đổi lệnh trong Cài đặt → Chung.")
    }

    /// Every new key in both tables, non-empty, and different between the languages.
    @Test func everyNewStringHasEnglishAndVietnamese() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let tables: [String: [String]] = [
            "Terminal": [
                "terminal.aiSession.dismiss", "terminal.aiSession.notFound %@", "terminal.menu.newAISession",
                "terminal.newAISession", "terminal.newAISession.help",
            ],
            "Settings": [
                "settings.general.aiSession", "settings.general.aiSession.field", "settings.general.aiSession.note",
                "settings.keymap.action.newAISession",
            ],
        ]
        for (table, keys) in tables {
            for key in keys {
                let en = english.localizedString(forKey: key, value: nil, table: table)
                let vi = vietnamese.localizedString(forKey: key, value: nil, table: table)
                #expect(en != key, "\(key) en")
                #expect(vi != key, "\(key) vi")
                #expect(en != vi, "\(key)")
            }
        }
    }
}
