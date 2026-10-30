import AppKit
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
}
