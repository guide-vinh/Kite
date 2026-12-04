import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// G7 (FR-TERM-104) in the App: ⌥⌘↑ / ⌥⌘↓ in both presets, in the `.terminal` context, without conflicts; their
/// Keymap rows and View menu items; what the items can do (no focus, a session without agent-turn marks, Kite's engine) with their help tags in
/// English and Vietnamese; and that the jump reaches the focused tab's session only.
@MainActor
struct TerminalAgentTurnCommandTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let keys: [(ShortcutAction, Shortcut, String)] = [
        (
            .jumpToPreviousAgentTurn,
            Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.option, .command]),
            "terminal.menu.previousAgentTurn"
        ),
        (
            .jumpToNextAgentTurn,
            Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.option, .command]),
            "terminal.menu.nextAgentTurn"
        ),
    ]

    @Test(arguments: KeymapPreset.allCases)
    func everyPresetBindsTheKeysInTheTerminalContextWithoutConflicts(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        for (action, shortcut, _) in Self.keys {
            #expect(keymap.shortcut(for: action) == shortcut, "\(preset) \(action)")
            #expect(ShortcutRegistry.context(of: action) == .terminal)
            #expect(keymap.bindings.filter { $0.shortcut == shortcut }.map(\.action) == [action], "\(preset)")
            #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(shortcut))
        }
        #expect(keymap.conflicts().isEmpty, "\(preset): \(keymap.conflicts())")
    }

    @Test(arguments: ["en", "vi"])
    func keymapRowsAndHelpTagsAreLocalized(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let titles: [ShortcutAction: [String: String]] = [
            .jumpToPreviousAgentTurn: ["en": "Previous Agent Turn", "vi": "Lượt AI trước"],
            .jumpToNextAgentTurn: ["en": "Next Agent Turn", "vi": "Lượt AI tiếp theo"],
        ]
        for preset in KeymapPreset.allCases {
            let rows = KeymapTable.rows(for: ShortcutRegistry.keymap(for: preset), bundle: bundle)
            for (action, shortcut, _) in Self.keys {
                let row = try #require(rows.first { $0.kind == .action(action) })
                #expect(row.title == titles[action]?[language], "\(preset) \(action) \(language)")
                #expect(row.shortcutText == shortcut.displayText(bundle: bundle))
            }
        }
        let engine = TerminalAgentTurnAvailability.unsupportedEngine.reason(bundle: bundle)
        #expect(engine == (language == "en"
                ? "Needs the Kite terminal engine (Settings › Shell › Engine)"
                : "Cần bộ máy Terminal Kite (Cài đặt › Dòng lệnh › Bộ máy)"))
        #expect(TerminalAgentTurnAvailability.noFocus.reason(bundle: bundle) != nil)
        #expect(TerminalAgentTurnAvailability.available.reason(bundle: bundle) == nil)
    }

    @Test func theViewMenuHasTheItemsWithTheirKeys() async throws {
        let items = try await MainMenuProbe.allItems()
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        let previousPrompt = String(localized: "terminal.menu.previousPrompt", table: "Terminal")
        let prompt = try #require(items.first { $0.title == previousPrompt })
        for (action, shortcut, key) in Self.keys {
            let title = String(localized: String.LocalizationValue(key), table: "Terminal")
            let item = try #require(items.first { $0.title == title }, "\(key)")
            #expect(keymap.shortcut(for: action) == shortcut)
            #expect(item.keyEquivalent == shortcut.menuKeyEquivalent, "\(key)")
            #expect(item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == [.option, .command])
            #expect(item.menu === prompt.menu, "beside Previous / Next Prompt")
            #expect(!item.isEnabled, "\(key): no terminal has focus in the test host")
        }
    }

    @Test func availabilityFollowsFocusAndEngineAndTheJumpReachesTheFocusedTabOnly() async throws {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.project)
        defer { workspace.close() }
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        workspace.terminal.openTab(workingDirectory: nil)
        let terminal = workspace.terminal
        let first = try #require(terminal.tabs[0].session as? FakeTerminalSession)
        let second = try #require(terminal.tabs[1].session as? FakeTerminalSession)
        #expect(terminal.agentTurnAvailability == .noFocus)
        #expect(!terminal.jumpToAgentTurn(.previous))
        terminal.updateFocus(tabID: terminal.tabs[1].id, isFocused: true)
        #expect(terminal.agentTurnAvailability == .available)
        #expect(terminal.jumpToAgentTurn(.previous))
        #expect(terminal.jumpToAgentTurn(.next))
        #expect(second.agentTurnJumps == [.previous, .next])
        #expect(first.agentTurnJumps.isEmpty)
        first.supportsAgentTurns = false
        terminal.updateFocus(tabID: terminal.tabs[0].id, isFocused: true)
        #expect(terminal.agentTurnAvailability == .unsupportedEngine)
    }
}
