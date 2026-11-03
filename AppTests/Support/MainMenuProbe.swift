import AppKit
@testable import Kite
import Testing

/// Reads the running (hosted) app's real main menu, built by SwiftUI from `KiteApp`'s commands.
@MainActor
enum MainMenuProbe {
    /// Every item of `menu` and its submenus, depth first.
    static func items(in menu: NSMenu) -> [NSMenuItem] {
        menu.items.flatMap { item in [item] + (item.submenu.map(items(in:)) ?? []) }
    }

    /// Every item of the main menu, once SwiftUI has built it.
    static func allItems() async throws -> [NSMenuItem] {
        let hasMenu = await waitUntil { NSApp.mainMenu.map { !items(in: $0).isEmpty } ?? false }
        try #require(hasMenu, "the hosted app has no main menu")
        return try items(in: #require(NSApp.mainMenu))
    }

    /// The items whose key equivalent is `key` with exactly `modifiers` (device-independent flags only).
    static func items(key: String, modifiers: NSEvent.ModifierFlags) async throws -> [NSMenuItem] {
        try await allItems().filter { item in
            item.keyEquivalent == key
                && item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == modifiers
        }
    }

    /// The items whose key equivalent is `shortcut`.
    static func items(for shortcut: Shortcut) async throws -> [NSMenuItem] {
        try await items(key: shortcut.menuKeyEquivalent, modifiers: shortcut.modifierFlags)
    }

    /// The hidden ⌘= alias item the app delegate installed (`CodeFontBiggerAlias`), once it is in the main menu.
    static func biggerAliasItem() async throws -> NSMenuItem {
        let installed = await waitUntil {
            NSApp.mainMenu.map { items(in: $0).contains { $0.identifier == CodeFontBiggerAlias.identifier } } ?? false
        }
        try #require(installed, "the app delegate has not installed the Bigger alias")
        return try #require(try await allItems().first { $0.identifier == CodeFontBiggerAlias.identifier })
    }

    /// The hosted app's own keymap settings (the one `AppEnvironment` instance), reached through the alias item's
    /// target, which holds it.
    static func appKeymapSettings() async throws -> KeymapSettingsViewModel {
        let alias = try await biggerAliasItem()
        return try #require((alias.target as? CodeFontBiggerAlias)?.keymapSettings)
    }

    /// The hosted app's current keymap.
    static func appKeymap() async throws -> Keymap {
        try await appKeymapSettings().keymap
    }
}
