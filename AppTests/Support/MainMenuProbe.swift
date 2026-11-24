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

    /// The item of the main menu that AppKit will match for `shortcut`, after applying any update SwiftUI left pending
    /// in the menu that holds it.
    ///
    /// SwiftUI applies a change of its commands to the `NSMenuItem`s only in `menuNeedsUpdate`, which AppKit also sends
    /// during a key-equivalent search, and when it applies one it replaces the menu's items with new objects (and drops
    /// foreign items such as the ⌘= alias). Earlier hosted tests leave such an update pending (measured after a preset
    /// switch followed by a key search, and after every `NSApp.sendEvent` key event), so an item read before the search
    /// can be detached by the search itself. This sends the update as AppKit would, reads the item again, and requires
    /// that a second update keeps that same object: nothing is pending, so the search matches exactly the returned
    /// item. Synchronous, so no run-loop turn can queue a new update before the caller sends its event.
    static func upToDateItem(for shortcut: Shortcut) throws -> NSMenuItem {
        let mainMenu = try #require(NSApp.mainMenu)
        func current() -> NSMenuItem? {
            items(in: mainMenu).first { item in
                let mask = item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask)
                return item.keyEquivalent == shortcut.menuKeyEquivalent && mask == shortcut.modifierFlags
            }
        }
        let pending = try #require(current()?.menu, "no item for \(shortcut.displayText())")
        update(pending)
        let item = try #require(current(), "no item for \(shortcut.displayText()) after the update")
        try update(#require(item.menu))
        try #require(current() === item, "a second update replaced the item again: an update is still pending")
        return item
    }

    /// Sends `menuNeedsUpdate` to `menu`'s top-level menu first, then down to `menu` (a submenu such as View > Tool
    /// Windows is rebuilt when its parent menu updates, as AppKit's key search does with every menu on the way).
    private static func update(_ menu: NSMenu) {
        var chain: [NSMenu] = []
        var current: NSMenu? = menu
        while let candidate = current, candidate !== NSApp.mainMenu {
            chain.insert(candidate, at: 0)
            current = candidate.supermenu
        }
        for menu in chain {
            menu.delegate?.menuNeedsUpdate?(menu)
        }
    }

    /// The hidden ⌘= alias item the app delegate installed (`CodeFontBiggerAlias`), once it is in the main menu.
    static func biggerAliasItem() async throws -> NSMenuItem {
        try await aliasItem(CodeFontBiggerAlias.identifier)
    }

    /// The hidden alias item with `identifier` the app delegate installed (`HiddenMenuAlias`), once it is in the
    /// main menu.
    static func aliasItem(_ identifier: NSUserInterfaceItemIdentifier) async throws -> NSMenuItem {
        let installed = await waitUntil {
            NSApp.mainMenu.map { items(in: $0).contains { $0.identifier == identifier } } ?? false
        }
        try #require(installed, "the app delegate has not installed the alias \(identifier.rawValue)")
        return try #require(try await allItems().first { $0.identifier == identifier })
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

    /// Sets the hosted app's preset, waits until the real menu has its Bigger and Quick Open keys, and returns the
    /// preset it replaced (for the caller to put back with `usePreset(_:)`). x1a2: the tests that claim a terminal
    /// keeps no menu key from the menu run on Kite classic, whose zoom keys have ⌘ (JetBrains' ⌃⇧= / ⌃⇧- are taken
    /// off the items while a terminal has focus, FR-TERM-34).
    @discardableResult
    static func usePreset(_ preset: KeymapPreset) async throws -> KeymapPreset {
        let settings = try await appKeymapSettings()
        let original = settings.preset
        settings.preset = preset
        let keymap = ShortcutRegistry.keymap(for: preset)
        let keys = try [ShortcutAction.codeFontBigger, .quickOpen].map { try #require(keymap.shortcut(for: $0)) }
        let shown = await waitUntil {
            for key in keys where await (try? items(for: key).count) != 1 {
                return false // Not rebuilt yet: keep polling.
            }
            return true
        }
        try #require(shown, "the main menu does not show the \(preset) keys")
        return original
    }
}
