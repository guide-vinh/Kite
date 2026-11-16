import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Copy Clean (step 50 A11, FR-TERM-70) in the App: ⌥⌘C in both presets, in the `.terminal` context, without
/// conflicts; its Keymap row in English and Vietnamese; its Edit menu item with the key (disabled without a focused
/// terminal); and the action reaching only the focused tab's session (fake sessions).
@MainActor
struct TerminalCopyCleanShortcutTests {
    private static let key = Shortcut(key: "c", modifiers: [.option, .command])
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)

    @Test(arguments: KeymapPreset.allCases)
    func everyPresetBindsOptionCommandCInTheTerminalContext(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .copyClean) == Self.key)
        #expect(ShortcutRegistry.context(of: .copyClean) == .terminal)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.copyClean], "\(preset)")
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
        #expect(keymap.shortcut(for: .copyClean) != Shortcut(key: "c", modifiers: [.command]), "⌘C stays Copy")
        #expect(keymap.conflicts().isEmpty, "\(preset): \(keymap.conflicts())")
    }

    @Test(arguments: ["en", "vi"])
    func keymapShowsTheRow(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let titles = ["en": "Copy Clean", "vi": "Sao chép gọn"]
        for preset in KeymapPreset.allCases {
            let rows = KeymapTable.rows(for: ShortcutRegistry.keymap(for: preset), bundle: bundle)
            let row = try #require(rows.first { $0.kind == .action(.copyClean) })
            #expect(row.title == titles[language], "\(preset) \(language)")
            #expect(!row.isUnbound)
            #expect(row.shortcutText == Self.key.displayText(bundle: bundle))
        }
    }

    @Test func theEditMenuHasTheItemWithItsKey() async throws {
        let items = try await MainMenuProbe.allItems()
        let title = String(localized: "terminal.menu.copyClean", table: "Terminal")
        let item = try #require(items.first { $0.title == title })
        #expect(item.keyEquivalent == Self.key.menuKeyEquivalent)
        #expect(item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == [.option, .command])
        #expect(!item.isEnabled, "no terminal has focus in the test host")
        let clearTitle = String(localized: "terminal.menu.clearTerminal", table: "Terminal")
        let clear = try #require(items.first { $0.title == clearTitle })
        #expect(item.menu === clear.menu, "in the Edit menu with Clear Terminal")
    }

    @Test func theActionReachesOnlyTheFocusedSession() async throws {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        workspace.terminal.openTab(workingDirectory: nil)
        defer { workspace.close() }
        let terminal = workspace.terminal
        let first = try #require(terminal.tabs[0].session as? FakeTerminalSession)
        let second = try #require(terminal.tabs[1].session as? FakeTerminalSession)
        #expect(!terminal.copyCleanFocusedTerminal(), "no focus: nothing is copied")
        #expect(first.copyCleanCount == 0 && second.copyCleanCount == 0)
        first.copyCleanResult = true
        terminal.updateFocus(tabID: terminal.tabs[0].id, isFocused: true)
        #expect(terminal.copyCleanFocusedTerminal())
        #expect(first.copyCleanCount == 1 && second.copyCleanCount == 0)
        terminal.updateFocus(tabID: terminal.tabs[1].id, isFocused: true)
        #expect(!terminal.copyCleanFocusedTerminal(), "the second tab has no selection")
        #expect(first.copyCleanCount == 1 && second.copyCleanCount == 1)
    }
}
