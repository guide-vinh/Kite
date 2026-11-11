import AppKit
@testable import Kite
import Testing

/// View > Markdown Preview in the hosted app's real main menu: one item, in the View menu after the editor's View
/// items, disabled without a Markdown tab (the hosted app has no project window), with ⇧⌘V in the current preset; ⇧⌘V
/// is bound to it alone in every preset and conflicts with nothing.
@MainActor
struct MarkdownPreviewMenuTests {
    private static let title = String(localized: "preview.menu.markdownPreview", table: "Preview")
    private static let key = Shortcut(key: "v", modifiers: [.command, .shift])

    private func item() async throws -> NSMenuItem {
        let matching = try await MainMenuProbe.allItems().filter { $0.title == Self.title }
        try #require(matching.count == 1, "\(Self.title): \(matching.count) items")
        return try #require(matching.first)
    }

    @Test func theItemIsInTheViewMenuAfterShowWhitespace() async throws {
        let preview = try await item()
        let whitespace = try #require(try await MainMenuProbe.allItems().first {
            $0.title == String(localized: "editor.menu.showWhitespace", table: "Editor")
        })
        let menu = try #require(preview.menu)
        #expect(whitespace.menu === menu)
        #expect(menu.index(of: preview) > menu.index(of: whitespace), "\(menu.items.map(\.title))")
    }

    @Test func withoutAMarkdownTabTheItemIsDisabled() async throws {
        let preview = try await item()
        preview.menu?.update()
        #expect(!preview.isEnabled)
        #expect(preview.state == .off)
    }

    @Test func theItemHasTheKeymapsKey() async throws {
        let keymap = try await MainMenuProbe.appKeymap()
        let preview = try await item()
        #expect(KeymapMenuLiveTests.hasKey(preview, keymap.shortcut(for: .markdownPreview)))
    }

    @Test(arguments: KeymapPreset.allCases)
    func shiftCommandVIsTheMarkdownPreviewAloneInEveryPreset(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .markdownPreview) == Self.key)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.markdownPreview])
        #expect(keymap.conflicts().isEmpty)
        #expect(ShortcutRegistry.context(of: .markdownPreview) == .global)
    }
}
