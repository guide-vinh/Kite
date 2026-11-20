import AppKit
@testable import Kite
import Testing

/// File > Open File… (⌥⌘O, FR-PRJ-11): the same key in both presets, no conflict, not reserved, exactly one main-menu
/// item, directly below Open Folder… and always enabled (the Welcome window and every project window), its title
/// localized, and the panel's configuration. The key with a terminal focused: `KeymapKeyDispatchTests`.
@MainActor
struct OpenFileShortcutTests {
    private static let key = Shortcut(key: "o", modifiers: [.option, .command])

    @Test(arguments: KeymapPreset.allCases)
    func optionCommandOInBothPresets(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .openFile) == Self.key)
        #expect(ShortcutRegistry.context(of: .openFile) == .global)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.openFile])
        #expect(keymap.conflicts().isEmpty)
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
        #expect(keymap.shortcut(for: .openFolder) == Shortcut(key: "o", modifiers: [.command]), "⌘O stays")
    }

    @Test func titlesAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ShortcutAction.openFile.title(bundle: english) == "Open File…")
        #expect(ShortcutAction.openFile.title(bundle: vietnamese) == "Mở tệp…")
        #expect(String(localized: "menu.openFile", bundle: english) == "Open File…")
        #expect(String(localized: "menu.openFile", bundle: vietnamese) == "Mở tệp…")
    }

    @Test func exactlyOneEnabledMenuItemSitsDirectlyBelowOpenFolder() async throws {
        let items = try await MainMenuProbe.items(for: Self.key)
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try #require(items.first)
        #expect(item.title == ShortcutAction.openFile.title())
        let menu = try #require(item.menu)
        let openFolder = try #require(try await MainMenuProbe.items(key: "o", modifiers: [.command]).first)
        #expect(openFolder.menu === menu)
        #expect(menu.index(of: openFolder) + 1 == menu.index(of: item))
        #expect(try MainMenuProbe.upToDateItem(for: Self.key).isEnabled)
    }

    @Test func thePanelChoosesSeveralFilesAndNoFolders() {
        let panel = NSOpenPanel()
        OpenPanelFilePicker().configure(panel)
        #expect(panel.canChooseFiles)
        #expect(!panel.canChooseDirectories)
        #expect(panel.allowsMultipleSelection)
        #expect(!panel.canCreateDirectories)
        #expect(panel.prompt == String(localized: "panel.openFile.prompt"))
        #expect(panel.message == String(localized: "panel.openFile.message"))
        #expect(!panel.message.isEmpty && panel.message != "panel.openFile.message")
    }
}
