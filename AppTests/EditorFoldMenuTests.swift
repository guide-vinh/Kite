import AppKit
@testable import Kite
import Testing

/// View > Fold, Unfold, Fold All and Unfold All (step 44 item 5) in the hosted app's real main menu: in the View menu
/// in that order, under Show Whitespace and above Markdown Preview; disabled without a focused editor (the hosted app
/// has no project window), with the current keymap's keys. Their real key events per preset are checked in
/// `KeymapMenuLiveTests+EditorActions`.
@MainActor
struct EditorFoldMenuTests {
    private static let titles = [
        "editor.menu.fold",
        "editor.menu.unfold",
        "editor.menu.foldAll",
        "editor.menu.unfoldAll",
    ]
    .map { String(localized: String.LocalizationValue($0), table: "Editor") }
    private static let actions: [ShortcutAction] = [.foldRegion, .unfoldRegion, .foldAll, .unfoldAll]

    private func item(titled title: String) async throws -> NSMenuItem {
        let matching = try await MainMenuProbe.allItems().filter { $0.title == title }
        try #require(matching.count == 1, "\(title): \(matching.count) items")
        return try #require(matching.first)
    }

    @Test func itemsAreInTheViewMenuInOrderBetweenShowWhitespaceAndMarkdownPreview() async throws {
        let whitespace = try await item(titled: String(localized: "editor.menu.showWhitespace", table: "Editor"))
        let preview = try await item(titled: String(localized: "preview.menu.markdownPreview", table: "Preview"))
        let viewMenu = try #require(whitespace.menu)
        var previous = viewMenu.index(of: whitespace)
        for title in Self.titles {
            let item = try await item(titled: title)
            #expect(item.menu === viewMenu, "\(title)")
            #expect(viewMenu.index(of: item) > previous, "\(title) comes after the item before it")
            previous = viewMenu.index(of: item)
        }
        #expect(preview.menu === viewMenu)
        #expect(viewMenu.index(of: preview) > previous, "\(viewMenu.items.map(\.title))")
    }

    @Test func itemsAreDisabledWithoutAFocusedEditorAndCarryTheKeymapsKeys() async throws {
        let keymap = try await MainMenuProbe.appKeymap()
        for (title, action) in zip(Self.titles, Self.actions) {
            let item = try await item(titled: title)
            #expect(!item.isEnabled, "\(title)")
            let shortcut = try #require(keymap.shortcut(for: action), "\(action)")
            let key = Shortcut(menuKey: item.keyEquivalent, modifierMask: item.keyEquivalentModifierMask)
            #expect(key == shortcut, "\(title)")
        }
    }

    @Test(arguments: KeymapPreset.allCases)
    func everyPresetBindsTheFoldingActionsWithoutConflict(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.conflicts().isEmpty)
        let shortcuts = Self.actions.compactMap(keymap.shortcut(for:))
        #expect(shortcuts.count == Self.actions.count)
        #expect(Set(shortcuts).count == shortcuts.count)
        for action in Self.actions {
            #expect(ShortcutRegistry.context(of: action) == .global, "\(action)")
        }
    }
}
