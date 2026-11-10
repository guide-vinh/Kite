import AppKit
@testable import Kite
import Testing

/// Round A2's items in the hosted app's real main menu: Replace…, Go to Line… and the Line group in the Edit menu next
/// to Find…, Recent Files… in the File menu next to Open Quickly…. The hosted app has no project window, so every one
/// is disabled (they need a focused editor, Recent Files a project window). Their keys per preset are checked in
/// `KeymapMenuLiveTests+EditorActions` (the suite that switches presets).
@MainActor
struct EditorLineMenuTests {
    private static let editTitles = [
        "editor.menu.replace", "editor.menu.goToLine", "editor.menu.toggleLineComment", "editor.menu.duplicateLine",
        "editor.menu.deleteLine", "editor.menu.moveLineUp", "editor.menu.moveLineDown",
        "editor.menu.selectNextOccurrence",
    ].map { String(localized: String.LocalizationValue($0), table: "Editor") }

    private func item(titled title: String) async throws -> NSMenuItem {
        let matching = try await MainMenuProbe.allItems().filter { $0.title == title }
        try #require(matching.count == 1, "\(title): \(matching.count) items")
        return try #require(matching.first)
    }

    @Test func editorItemsAreInTheEditMenuInOrder() async throws {
        let find = try await item(titled: String(localized: "editor.menu.find", table: "Editor"))
        let editMenu = try #require(find.menu)
        var previousIndex = editMenu.index(of: find)
        for title in Self.editTitles {
            let item = try await item(titled: title)
            #expect(item.menu === editMenu, "\(title)")
            let index = editMenu.index(of: item)
            #expect(index > previousIndex, "\(title) comes after the item before it")
            previousIndex = index
        }
    }

    @Test func recentFilesFollowsOpenQuicklyInTheFileMenu() async throws {
        let openQuickly = try await item(titled: String(localized: "search.menu.openQuickly", table: "Search"))
        let recent = try await item(titled: String(localized: "search.menu.recentFiles", table: "Search"))
        let fileMenu = try #require(openQuickly.menu)
        #expect(recent.menu === fileMenu)
        #expect(fileMenu.index(of: recent) == fileMenu.index(of: openQuickly) + 1)
    }

    @Test func withoutAProjectWindowEveryItemIsDisabled() async throws {
        let titles = Self.editTitles + [String(localized: "search.menu.recentFiles", table: "Search")]
        for title in titles {
            let item = try await item(titled: title)
            item.menu?.update()
            #expect(!item.isEnabled, "\(title)")
        }
    }

    @Test func deleteLineHasNoMenuKeyEquivalent() async throws {
        let deleteLine = try await item(titled: String(localized: "editor.menu.deleteLine", table: "Editor"))
        #expect(deleteLine.keyEquivalent.isEmpty, "its key is the editor's key command (EditorLineKeyCommands)")
    }
}
