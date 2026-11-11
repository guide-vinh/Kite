import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The terminal's own keys (brief 49 Peer 4, plan 49 §7.4): ⌘↑ / ⌘↓ / ⌘K in both presets, in the new `.terminal`
/// context, without conflicts; their Keymap rows; their menu items (Edit and View) and Search Everywhere actions; and
/// the items' enablement that keeps the keys away from the program while a terminal has focus and leaves them to the
/// editor otherwise.
@MainActor
struct TerminalBlockShortcutTests {
    private static let keys: [(ShortcutAction, Shortcut)] = [
        (.jumpToPreviousPrompt, Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.command])),
        (.jumpToNextPrompt, Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.command])),
        (.clearTerminal, Shortcut(key: "k", modifiers: [.command])),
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

    @Test func theTerminalContextOverlapsOnlyGlobalAndItself() {
        for context in ShortcutContext.allCases {
            let expected = context == .global || context == .terminal
            #expect(ShortcutContext.terminal.overlaps(context) == expected, "\(context)")
            #expect(context.overlaps(.terminal) == expected, "\(context)")
        }
    }

    @Test(arguments: ["en", "vi"])
    func keymapShowsTheRows(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let titles: [ShortcutAction: [String: String]] = [
            .jumpToPreviousPrompt: ["en": "Previous Prompt", "vi": "Dấu nhắc trước"],
            .jumpToNextPrompt: ["en": "Next Prompt", "vi": "Dấu nhắc kế tiếp"],
            .clearTerminal: ["en": "Clear Terminal", "vi": "Xoá màn hình Terminal"],
        ]
        for preset in KeymapPreset.allCases {
            let rows = KeymapTable.rows(for: ShortcutRegistry.keymap(for: preset), bundle: bundle)
            for (action, shortcut) in Self.keys {
                let row = try #require(rows.first { $0.kind == .action(action) })
                #expect(row.title == titles[action]?[language], "\(preset) \(action) \(language)")
                #expect(!row.isUnbound)
                #expect(row.shortcutText == shortcut.displayText(bundle: bundle))
            }
        }
    }

    /// The keyed items act whenever a terminal has focus (the menu takes the key before the terminal view, so the
    /// program never gets it) and are disabled otherwise (the editor keeps ⌘↑ / ⌘↓); the output items need marks.
    @Test func enablementKeepsTheKeysFromTheProgramAndLeavesThemToTheEditor() {
        let noFocus = TerminalCommandBlockAvailability.noFocus
        let unmarked = TerminalCommandBlockAvailability.needsShellIntegration
        let marked = TerminalCommandBlockAvailability.available
        #expect(!noFocus.hasFocus && !noFocus.hasPromptMarks)
        #expect(unmarked.hasFocus && !unmarked.hasPromptMarks)
        #expect(marked.hasFocus && marked.hasPromptMarks)
    }

    @Test func theMenusHaveTheItemsWithTheirKeysAndSearchEverywhereFindsThem() async throws {
        let items = try await MainMenuProbe.allItems()
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        let titles = [
            "terminal.menu.previousPrompt": ShortcutAction.jumpToPreviousPrompt,
            "terminal.menu.nextPrompt": .jumpToNextPrompt, "terminal.menu.clearTerminal": .clearTerminal,
        ]
        for (key, action) in titles {
            let title = String(localized: String.LocalizationValue(key), table: "Terminal")
            let item = try #require(items.first { $0.title == title }, "\(key)")
            let shortcut = try #require(keymap.shortcut(for: action))
            #expect(item.keyEquivalent == shortcut.menuKeyEquivalent, "\(key)")
            #expect(item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == [.command])
            #expect(!item.isEnabled, "\(key): no terminal has focus in the test host")
        }
        let outputTitles = ["terminal.menu.selectLastOutput", "terminal.menu.copyLastOutput"].map {
            String(localized: String.LocalizationValue($0), table: "Terminal")
        }
        let clearTitle = String(localized: "terminal.menu.clearTerminal", table: "Terminal")
        let clear = try #require(items.first { $0.title == clearTitle })
        for title in outputTitles {
            let item = try #require(items.first { $0.title == title }, "\(title)")
            #expect(item.menu === clear.menu, "the output items are in the Edit menu with Clear Terminal")
            #expect(item.keyEquivalent.isEmpty)
        }
        let actions = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        ).searchEverywhere.actions.actions()
        for query in ["prompt", "clear terminal", "output of last"] {
            let found = SearchEverywhereRanking.actions(actions, query: query, recent: [])
            #expect(!found.isEmpty, "\(query)")
        }
    }
}
