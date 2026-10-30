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

    /// Find Next ⌘G, Find Previous ⇧⌘G and Use Selection for Find ⌘E sit in the Edit menu with Find… (⌘F).
    @Test(arguments: [
        (ShortcutAction.findNext, "editor.menu.findNext"),
        (ShortcutAction.findPrevious, "editor.menu.findPrevious"),
        (ShortcutAction.useSelectionForFind, "editor.menu.useSelectionForFind"),
    ])
    func findItemIsInTheEditMenu(action: ShortcutAction, titleKey: String) async throws {
        let shortcut = ShortcutRegistry.shortcut(for: action)
        let item = try await onlyItem(key: String(shortcut.key), modifiers: Self.flags(shortcut))
        #expect(item.title == String(localized: String.LocalizationValue(titleKey), table: "Editor"))
        let find = try await onlyItem(key: "f", modifiers: .command)
        #expect(item.menu === find.menu)
    }

    private static func flags(_ shortcut: Shortcut) -> NSEvent.ModifierFlags {
        shortcut.modifiers.reduce(into: NSEvent.ModifierFlags()) { result, modifier in
            switch modifier {
            case .command: result.insert(.command)
            case .shift: result.insert(.shift)
            case .option: result.insert(.option)
            case .control: result.insert(.control)
            }
        }
    }
}
