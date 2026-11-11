import AppKit
@testable import Kite
import Testing

/// View > Soft Wrap and View > Show Whitespace (step 44) in the hosted app's real main menu: checkmark items in the
/// View menu next to the code font items, without a key equivalent; Show Whitespace's checkmark follows its setting.
@MainActor
struct EditorViewMenuTests {
    private static let softWrapTitle = String(localized: "editor.menu.softWrap", table: "Editor")
    private static let whitespaceTitle = String(localized: "editor.menu.showWhitespace", table: "Editor")

    private func item(_ title: String) async throws -> NSMenuItem {
        try #require(try await MainMenuProbe.allItems().first { $0.title == title }, "no \(title) item")
    }

    @Test func bothItemsAreInTheViewMenuWithoutAKey() async throws {
        let keymap = try await MainMenuProbe.appKeymap()
        let bigger = try await MainMenuProbe.items(for: #require(keymap.shortcut(for: .codeFontBigger)))
        let viewMenu = try #require(bigger.first?.menu)
        for title in [Self.softWrapTitle, Self.whitespaceTitle] {
            let item = try await item(title)
            #expect(item.menu === viewMenu, "\(title)")
            #expect(item.keyEquivalent.isEmpty, "\(title) has no default shortcut")
        }
        let titles = viewMenu.items.map(\.title)
        let softWrap = try #require(titles.firstIndex(of: Self.softWrapTitle))
        #expect(titles.firstIndex(of: Self.whitespaceTitle) == softWrap + 1)
    }

    @Test func showWhitespaceIsCheckedWhileOn() async throws {
        let before = try await item(Self.whitespaceTitle).state
        #expect(try await toggle(Self.whitespaceTitle, from: before), "the checkmark follows the setting")
        #expect(try await toggle(Self.whitespaceTitle, from: before == .on ? .off : .on))
        #expect(try await item(Self.whitespaceTitle).state == before)
    }

    /// Runs the item through its menu (as a click does), then waits (bounded) until SwiftUI shows the other state.
    private func toggle(_ title: String, from state: NSControl.StateValue) async throws -> Bool {
        let item = try await item(title)
        let menu = try #require(item.menu)
        menu.performActionForItem(at: menu.index(of: item))
        return await waitUntil {
            menu.delegate?.menuNeedsUpdate?(menu)
            return (menu.items.first { $0.title == title }?.state ?? state) != state
        }
    }
}
