import AppKit
@testable import Kite
import Testing

/// Checks the running (hosted) app's real main menu built by SwiftUI from `KiteApp`'s commands.
@MainActor
struct TerminalMenuTests {
    private func items(in menu: NSMenu) -> [NSMenuItem] {
        menu.items.flatMap { item in [item] + (item.submenu.map(items(in:)) ?? []) }
    }

    private func menuItems(key: String) async throws -> [NSMenuItem] {
        let hasMenu = await waitUntil { NSApp.mainMenu.map { !items(in: $0).isEmpty } ?? false }
        try #require(hasMenu, "the hosted app has no main menu")
        let mainMenu = try #require(NSApp.mainMenu)
        let matching = items(in: mainMenu).filter { item in
            item.keyEquivalent == key
                && item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == .command
        }
        let titles = matching.map(\.title)
        print("Menu items with ⌘\(key.uppercased()): \(titles)")
        return matching
    }

    @Test func exactlyOneCommandWItem() async throws {
        let matching = try await menuItems(key: "w")
        #expect(matching.count == 1)
    }

    @Test func exactlyOneCommandTItem() async throws {
        let matching = try await menuItems(key: "t")
        #expect(matching.count == 1)
    }
}
