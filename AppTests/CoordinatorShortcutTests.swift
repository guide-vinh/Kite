import AppKit
@testable import Kite
import Testing

/// Step 52, ⌃⌥⌘A "Coordinator": the same key in both presets, no conflict, not reserved, one Window menu item directly
/// above Switch Project…, enabled without a project window (the Welcome window may be key), and localized.
@MainActor
struct CoordinatorShortcutTests {
    private static let key = Shortcut(key: "a", modifiers: [.control, .option, .command])

    @Test(arguments: KeymapPreset.allCases)
    func controlOptionCommandAInBothPresets(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .openCoordinator) == Self.key)
        #expect(ShortcutRegistry.context(of: .openCoordinator) == .global)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.openCoordinator])
        #expect(keymap.conflicts().isEmpty)
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
    }

    @Test func titleIsLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ShortcutAction.openCoordinator.title(bundle: english) == "Coordinator")
        #expect(ShortcutAction.openCoordinator.title(bundle: vietnamese) == "Agent tổng")
    }

    @Test func exactlyOneMenuItemSitsDirectlyAboveSwitchProject() async throws {
        let items = try await MainMenuProbe.items(for: Self.key)
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try #require(items.first)
        #expect(item.title == ShortcutAction.openCoordinator.title())
        let menu = try #require(item.menu)
        let switcher = try #require(try await MainMenuProbe.items(key: "p", modifiers: [.control, .command]).first)
        #expect(switcher.menu === menu)
        #expect(menu.index(of: item) + 1 == menu.index(of: switcher))
    }

    @Test func theMenuItemIsEnabledWithoutAProjectWindow() throws {
        let item = try MainMenuProbe.upToDateItem(for: Self.key)
        #expect(item.isEnabled)
    }

    @Test func theRailTileStringsReadInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(english.localizedString(forKey: "projectRail.coordinator", value: nil, table: "ProjectRail")
            == "Coordinator")
        #expect(vietnamese.localizedString(forKey: "projectRail.coordinator", value: nil, table: "ProjectRail")
            == "Agent tổng")
        let help = "projectRail.coordinator.help"
        #expect(english.localizedString(forKey: help, value: nil, table: "ProjectRail") != help)
        #expect(vietnamese.localizedString(forKey: help, value: nil, table: "ProjectRail") != help)
    }
}
