import AppKit
@testable import Kite
import SwiftUI
import Testing

/// File > Move to Trash (⌘⌫) and the Edit menu's find items, checked in the hosted app's real main menu (the
/// technique of `TerminalMenuTests`): a `CommandGroup` placement SwiftUI does not render would pass any model test.
@MainActor
struct FileAndFindMenuTests {
    /// `KeyEquivalent.delete` as AppKit stores it (U+0008, backspace).
    private static let deleteKey = String(KeyEquivalent.delete.character)

    private func onlyItem(key: String, modifiers: NSEvent.ModifierFlags) async throws -> NSMenuItem {
        let matching = try await MainMenuProbe.items(key: key, modifiers: modifiers)
        print("Menu items with \(modifiers.rawValue) + \(key.debugDescription): \(matching.map(\.title))")
        #expect(matching.count == 1)
        return try #require(matching.first)
    }

    @Test func moveToTrashIsInTheFileMenuWithCommandDelete() async throws {
        let trash = try await onlyItem(key: Self.deleteKey, modifiers: .command)
        #expect(trash.title == String(localized: "contextMenu.moveToTrash", table: "Workspace"))
        let close = try await onlyItem(key: "w", modifiers: .command)
        let save = try await onlyItem(key: "s", modifiers: .command)
        let fileMenu = try #require(close.menu)
        print("File menu: \(fileMenu.items.map(\.title))")
        #expect(trash.menu === fileMenu)
        #expect(save.menu === fileMenu)
        // Order: … Save, Move to Trash, Close.
        #expect(fileMenu.index(of: save) < fileMenu.index(of: trash))
        #expect(fileMenu.index(of: trash) < fileMenu.index(of: close))
    }

    /// Find Next ⌘G, Find Previous ⇧⌘G and Use Selection for Find (⌘E in Kite classic, unbound in JetBrains) sit
    /// in the Edit menu with Find… (⌘F), with the hosted app's current keys.
    @Test(arguments: [
        (ShortcutAction.findNext, "editor.menu.findNext"),
        (ShortcutAction.findPrevious, "editor.menu.findPrevious"),
        (ShortcutAction.useSelectionForFind, "editor.menu.useSelectionForFind"),
    ])
    func findItemIsInTheEditMenu(action: ShortcutAction, titleKey: String) async throws {
        let title = String(localized: String.LocalizationValue(titleKey), table: "Editor")
        let titled = try await MainMenuProbe.allItems().filter { $0.title == title }
        #expect(titled.count == 1)
        let item = try #require(titled.first)
        if let shortcut = try await MainMenuProbe.appKeymap().shortcut(for: action) {
            #expect(try await onlyItem(key: shortcut.menuKeyEquivalent, modifiers: shortcut.modifierFlags) === item)
        } else {
            #expect(item.keyEquivalent.isEmpty, "unbound: the item stays, without a key")
        }
        let find = try await onlyItem(key: "f", modifiers: .command)
        #expect(item.menu === find.menu)
    }
}
