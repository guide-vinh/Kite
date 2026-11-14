import AppKit
@testable import Kite
import Testing

/// Command History's key, Keymap row, menu item and Search Everywhere action (brief 49 Peer 2, FR-TERM-21).
@MainActor
struct CommandHistoryShortcutTests {
    private static let shiftCommandH = Shortcut(key: "h", modifiers: [.command, .shift])

    @Test(arguments: KeymapPreset.allCases)
    func shiftCommandHInEveryPresetWithoutConflicts(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .showCommandHistory) == Self.shiftCommandH)
        #expect(ShortcutRegistry.context(of: .showCommandHistory) == .global)
        #expect(keymap.conflicts().isEmpty, "\(keymap.conflicts())")
        // Never ⌃R: the shell's own history search.
        #expect(keymap.shortcut(for: .showCommandHistory) != Shortcut(key: "r", modifiers: [.control]))
    }

    @Test(arguments: ["en", "vi"])
    func keymapShowsTheRow(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let rows = KeymapTable.rows(for: ShortcutRegistry.keymap(for: .jetBrains), bundle: bundle)
        let row = try #require(rows.first { $0.kind == .action(.showCommandHistory) })
        #expect(row.title == (language == "en" ? "Command History" : "Lịch sử lệnh"))
        #expect(!row.isUnbound)
        #expect(row.shortcutText == Self.shiftCommandH.displayText(bundle: bundle))
    }

    @Test func theFileMenuHasTheItemsAndSearchEverywhereFindsThem() async throws {
        let title = String(localized: "terminal.menu.commandHistory", table: "Terminal")
        let clearTitle = String(localized: "terminal.menu.clearCommandHistory", table: "Terminal")
        let items = try await MainMenuProbe.allItems()
        let item = try #require(items.first { $0.title == title })
        #expect(item.keyEquivalent == "h")
        #expect(item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == [.command, .shift])
        #expect(items.contains { $0.title == clearTitle && $0.menu === item.menu })
        let actions = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        ).searchEverywhere.actions.actions()
        for query in ["history", "command"] {
            let found = SearchEverywhereRanking.actions(actions, query: query, recent: [])
            #expect(found.contains { item in
                if case let .action(entry, _) = item {
                    return entry.title == title
                }
                return false
            }, "\(query)")
        }
    }
}
