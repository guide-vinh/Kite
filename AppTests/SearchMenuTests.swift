import AppKit
@testable import Kite
import Testing

/// Open Quickly… (Go to File: ⇧⌘O in JetBrains, ⌘P in Kite classic) and Find in Files… (⇧⌘F) in the hosted app's
/// real main menu, with the hosted app's current keys: SwiftUI's Print… (⌘P) is replaced, so exactly one Go to File
/// item exists, in the File menu; ⇧⌘F sits in the Edit menu with Find… (⌘F).
@MainActor
struct SearchMenuTests {
    @Test func exactlyOneGoToFileItemOpensQuicklyInTheFileMenu() async throws {
        let shortcut = try #require(try await MainMenuProbe.appKeymap().shortcut(for: .quickOpen))
        let matching = try await MainMenuProbe.items(for: shortcut)
        print("Menu items with \(shortcut.displayText()): \(matching.map(\.title))")
        #expect(matching.count == 1)
        let openQuickly = try #require(matching.first)
        #expect(openQuickly.title == String(localized: "search.menu.openQuickly", table: "Search"))
        let openFolder = try #require(try await MainMenuProbe.items(key: "o", modifiers: .command).first)
        #expect(openQuickly.menu === openFolder.menu)
        let all = try await MainMenuProbe.allItems()
        #expect(!all.contains { $0.action == #selector(NSView.printView(_:)) || $0.title == "Print…" })
        #expect(try await MainMenuProbe.items(key: "p", modifiers: .command).count <= 1, "Print… is gone")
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
