import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The terminal's scrollback keys (KX-03): ⌘PgUp / ⌘PgDn / ⌘Home / ⌘End in both presets, in the `.terminal` context,
/// without conflicts; their Keymap rows (EN and VI, with the key glyphs); their View menu items next to the prompt
/// items, disabled while no terminal has focus, and found by Search Everywhere. The keys reaching their items from
/// each engine's focused view is in `KeymapMenuLiveTests+TerminalBlocks`.
@MainActor
struct TerminalScrollbackShortcutTests {
    private static let keys: [(ShortcutAction, Shortcut)] = [
        (.scrollbackPageUp, Shortcut(key: KeyEquivalent.pageUp.character, modifiers: [.command])),
        (.scrollbackPageDown, Shortcut(key: KeyEquivalent.pageDown.character, modifiers: [.command])),
        (.scrollbackTop, Shortcut(key: KeyEquivalent.home.character, modifiers: [.command])),
        (.scrollbackBottom, Shortcut(key: KeyEquivalent.end.character, modifiers: [.command])),
    ]

    private static let menuKeys: [ShortcutAction: String] = [
        .scrollbackPageUp: "terminal.menu.scrollbackPageUp", .scrollbackPageDown: "terminal.menu.scrollbackPageDown",
        .scrollbackTop: "terminal.menu.scrollbackTop", .scrollbackBottom: "terminal.menu.scrollbackBottom",
    ]

    @Test(arguments: KeymapPreset.allCases)
    func everyPresetBindsTheKeysInTheTerminalContextWithoutConflicts(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        for (action, shortcut) in Self.keys {
            #expect(keymap.shortcut(for: action) == shortcut, "\(preset) \(action)")
            #expect(ShortcutRegistry.context(of: action) == .terminal)
            #expect(keymap.bindings.filter { $0.shortcut == shortcut }.map(\.action) == [action], "\(preset)")
            #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(shortcut))
        }
        #expect(keymap.conflicts().isEmpty, "\(preset): \(keymap.conflicts())")
    }

    @Test func eachMoveHasItsOwnAction() {
        let actions = TerminalScrollbackMove.allCases.map(\.shortcutAction)
        #expect(actions == [.scrollbackPageUp, .scrollbackPageDown, .scrollbackTop, .scrollbackBottom])
    }

    @Test(arguments: ["en", "vi"])
    func keymapShowsTheRows(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let titles: [ShortcutAction: [String: String]] = [
            .scrollbackPageUp: ["en": "Scroll Page Up", "vi": "Cuộn lên một trang"],
            .scrollbackPageDown: ["en": "Scroll Page Down", "vi": "Cuộn xuống một trang"],
            .scrollbackTop: ["en": "Scroll to Top", "vi": "Cuộn lên đầu"],
            .scrollbackBottom: ["en": "Scroll to Bottom", "vi": "Cuộn xuống cuối"],
        ]
        let glyphs: [ShortcutAction: String] = [
            .scrollbackPageUp: "⌘⇞", .scrollbackPageDown: "⌘⇟", .scrollbackTop: "⌘↖", .scrollbackBottom: "⌘↘",
        ]
        for preset in KeymapPreset.allCases {
            let rows = KeymapTable.rows(for: ShortcutRegistry.keymap(for: preset), bundle: bundle)
            for (action, shortcut) in Self.keys {
                let row = try #require(rows.first { $0.kind == .action(action) })
                #expect(row.title == titles[action]?[language], "\(preset) \(action) \(language)")
                #expect(!row.isUnbound)
                #expect(row.shortcutText == shortcut.displayText(bundle: bundle))
                #expect(row.shortcutText == glyphs[action], "\(preset) \(action) \(language)")
            }
        }
    }

    @Test(arguments: ["en", "vi"])
    func theMenuTitlesAreTranslated(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let english = try LocalizationBundle.bundle(for: "en")
        for key in Self.menuKeys.values.sorted() {
            let title = String(localized: String.LocalizationValue(key), table: "Terminal", bundle: bundle)
            #expect(!title.isEmpty && title != key, "\(language) \(key)")
            if language == "vi" {
                let inEnglish = String(localized: String.LocalizationValue(key), table: "Terminal", bundle: english)
                #expect(title != inEnglish, "\(key) has its own Vietnamese text")
            }
        }
    }

    @Test func theViewMenuHasTheItemsAfterThePromptItemsAndSearchEverywhereFindsThem() async throws {
        let items = try await MainMenuProbe.allItems()
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        let nextPrompt = try #require(items.first {
            $0.title == String(localized: "terminal.menu.nextPrompt", table: "Terminal")
        })
        let menu = try #require(nextPrompt.menu)
        var previousIndex = menu.index(of: nextPrompt)
        for (action, _) in Self.keys {
            let key = try #require(Self.menuKeys[action])
            let title = String(localized: String.LocalizationValue(key), table: "Terminal")
            let item = try #require(items.first { $0.title == title }, "\(key)")
            let shortcut = try #require(keymap.shortcut(for: action))
            #expect(item.keyEquivalent == shortcut.menuKeyEquivalent, "\(key)")
            #expect(item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == [.command])
            #expect(!item.isEnabled, "\(key): no terminal has focus in the test host")
            #expect(item.menu === menu, "\(key): in the View menu with the prompt items")
            let index = menu.index(of: item)
            #expect(index > previousIndex, "\(key): after the prompt items, in move order")
            previousIndex = index
        }
        let actions = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        ).searchEverywhere.actions.actions()
        for query in ["scroll page up", "scroll page down", "scroll to top", "scroll to bottom"] {
            let found = SearchEverywhereRanking.actions(actions, query: query, recent: [])
            #expect(!found.isEmpty, "\(query)")
        }
    }

    /// With no terminal focused the items stay disabled, so the main menu does not take the keys: they go on to the
    /// focused view (the editor's own page keys).
    @Test func withoutTerminalFocusTheMenuDoesNotTakeTheKeys() throws {
        let mainMenu = try #require(NSApp.mainMenu)
        for (action, shortcut) in Self.keys {
            let item = try MainMenuProbe.upToDateItem(for: shortcut)
            #expect(!item.isEnabled, "\(action)")
            #expect(try !mainMenu.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)), "\(action)")
        }
    }
}
