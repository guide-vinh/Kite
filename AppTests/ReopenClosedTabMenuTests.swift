import AppKit
@testable import Kite
import SwiftUI
import Testing

/// File > Reopen Closed Tab (REOPENTAB), checked in the hosted app's real main menu (the technique of
/// `FileAndFindMenuTests`): right after Close Tab / Close Window, with the keymap's ⌥⇧⌘T, the only item on that key.
@MainActor
struct ReopenClosedTabMenuTests {
    @Test func reopenClosedTabFollowsCloseInTheFileMenu() async throws {
        let title = String(localized: "reopenClosedTab.menu.title", table: "Workspace")
        let titled = try await MainMenuProbe.allItems().filter { $0.title == title }
        #expect(titled.count == 1)
        let item = try #require(titled.first)
        let shortcut = try #require(try await MainMenuProbe.appKeymap().shortcut(for: .reopenClosedTab))
        let keyed = try await MainMenuProbe.items(key: shortcut.menuKeyEquivalent, modifiers: shortcut.modifierFlags)
        #expect(keyed.count == 1)
        #expect(keyed.first === item)
        let close = try await MainMenuProbe.items(key: "w", modifiers: .command)
        let closeItem = try #require(close.first)
        let fileMenu = try #require(closeItem.menu)
        #expect(item.menu === fileMenu)
        #expect(fileMenu.index(of: item) == fileMenu.index(of: closeItem) + 1)
    }
}
