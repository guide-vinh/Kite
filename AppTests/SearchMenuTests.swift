import AppKit
@testable import Kite
import Testing

/// Open Quickly… (⌘P) and Find in Files… (⇧⌘F) in the hosted app's real main menu: SwiftUI's Print… (⌘P) is
/// replaced, so exactly one ⌘P item exists, in the File menu; ⇧⌘F sits in the Edit menu with Find… (⌘F).
@MainActor
struct SearchMenuTests {
    @Test func exactlyOneCommandPItemOpensQuicklyInTheFileMenu() async throws {
        let matching = try await MainMenuProbe.items(key: "p", modifiers: .command)
        print("Menu items with ⌘P: \(matching.map(\.title))")
        #expect(matching.count == 1)
        let openQuickly = try #require(matching.first)
        #expect(openQuickly.title == String(localized: "search.menu.openQuickly", table: "Search"))
        let openFolder = try #require(try await MainMenuProbe.items(key: "o", modifiers: .command).first)
        #expect(openQuickly.menu === openFolder.menu)
        let all = try await MainMenuProbe.allItems()
        #expect(!all.contains { $0.action == #selector(NSView.printView(_:)) || $0.title == "Print…" })
    }

    @Test func findInFilesIsInTheEditMenuWithShiftCommandF() async throws {
        let matching = try await MainMenuProbe.items(key: "f", modifiers: [.command, .shift])
        print("Menu items with ⇧⌘F: \(matching.map(\.title))")
        #expect(matching.count == 1)
        let findInFiles = try #require(matching.first)
        #expect(findInFiles.title == String(localized: "search.menu.findInFiles", table: "Search"))
        let find = try #require(try await MainMenuProbe.items(key: "f", modifiers: .command).first)
        #expect(findInFiles.menu === find.menu)
    }
}
