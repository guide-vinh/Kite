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

    /// ⌘W is the routed item of `TerminalCommands`, not the system Close (`performClose:`), which closed the whole
    /// window from an editor or a terminal on macOS 27 (FIXBASICS, BASICS2 bug 1).
    @Test func commandWIsTheRoutedItemNotTheSystemClose() async throws {
        let close = try #require(try await menuItems(key: "w").first)
        #expect(close.action != #selector(NSWindow.performClose(_:)))
        #expect(close.title != "Close")
    }

    /// The ⌘W item is enabled whatever the app's windows were when SwiftUI last built it (WELCOMECMDW): built at
    /// launch before any window, a "no window" read disabled it, and Welcome (no focused value) never rebuilt it, so ⌘W
    /// did nothing on the fresh Welcome window (hosted row dockreopen/c08-none-known).
    @Test func commandWItemIsEnabled() async throws {
        let close = try #require(try await menuItems(key: "w").first)
        close.menu?.update() // Validates the items as AppKit does before a key-equivalent search.
        #expect(close.isEnabled)
    }

    /// File > Save (`EditorCommands`) exists once, in the File menu before the routed Close item (`CloseCommands`,
    /// declared after `FileCommands`: … Save, Move to Trash, Close, as `FileAndFindMenuTests`), and does not
    /// displace ⌘W.
    @Test func exactlyOneCommandSItemBeforeClose() async throws {
        let matching = try await menuItems(key: "s")
        #expect(matching.count == 1)
        let save = try #require(matching.first)
        let close = try #require(try await menuItems(key: "w").first)
        let fileMenu = try #require(save.menu)
        print("File menu: \(fileMenu.items.map(\.title))")
        #expect(close.menu === fileMenu)
        #expect(fileMenu.index(of: save) < fileMenu.index(of: close))
    }

    /// Edit > Find… (`EditorCommands`): SwiftUI's Edit menu has no Find item of its own, so ⌘F exists exactly once,
    /// in the menu that holds Select All.
    @Test func exactlyOneCommandFItemInTheEditMenu() async throws {
        let matching = try await menuItems(key: "f")
        #expect(matching.count == 1)
        let find = try #require(matching.first)
        let selectAll = try #require(try await menuItems(key: "a").first)
        #expect(find.menu === selectAll.menu)
    }

    @Test func exactlyOneCommandTItem() async throws {
        let matching = try await menuItems(key: "t")
        #expect(matching.count == 1)
    }
}
