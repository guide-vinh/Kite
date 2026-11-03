import AppKit
@testable import Kite
import Testing

/// Show Previous Tab (⇧⌘[) and Show Next Tab (⇧⌘]) in the hosted app's real main menu (the technique of
/// `TerminalMenuTests`): one item each, in the Window menu, disabled while no editor has focus; ⌃Tab is not a menu
/// key equivalent (the focused editor handles it).
@MainActor
struct EditorTabMenuTests {
    @Test(arguments: [
        (ShortcutAction.selectNextTab, "editor.menu.nextTab"),
        (ShortcutAction.selectPreviousTab, "editor.menu.previousTab"),
    ])
    func tabSwitchingItemIsInTheWindowMenu(action: ShortcutAction, titleKey: String) async throws {
        let shortcut = try #require(try await MainMenuProbe.appKeymap().shortcut(for: action))
        let matching = try await MainMenuProbe.items(key: String(shortcut.key), modifiers: shortcut.modifierFlags)
        print(
            "Menu items with \(shortcut.displayText()): \(matching.map(\.title)) in \(matching.map { $0.menu?.title })"
        )
        #expect(matching.count == 1)
        let item = try #require(matching.first)
        #expect(item.title == String(localized: String.LocalizationValue(titleKey), table: "Editor"))
        let windowMenu = try #require(NSApp.windowsMenu)
        #expect(item.menu === windowMenu)
        #expect(!item.isEnabled, "no editor has focus in the test host")
    }

    @Test func controlTabIsNotAMenuKeyEquivalent() async throws {
        for action in [ShortcutAction.selectNextTabAlternate, .selectPreviousTabAlternate] {
            let shortcut = try #require(try await MainMenuProbe.appKeymap().shortcut(for: action))
            let matching = try await MainMenuProbe.items(key: String(shortcut.key), modifiers: shortcut.modifierFlags)
            #expect(matching.isEmpty)
        }
    }
}
