import AppKit
@testable import Kite
import Testing

/// G9: ⌃⌥⌘H "Send to Coordinator…", the same key in both presets, no conflict, not reserved, one menu item right after
/// Resume AI Session…, disabled without a project window, and localized.
@MainActor
struct SendToCoordinatorShortcutTests {
    private static let key = Shortcut(key: "h", modifiers: [.control, .option, .command])

    @Test(arguments: KeymapPreset.allCases)
    func controlOptionCommandHInBothPresets(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .sendToCoordinator) == Self.key)
        #expect(ShortcutRegistry.context(of: .sendToCoordinator) == .global)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.sendToCoordinator])
        #expect(keymap.conflicts().isEmpty)
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
    }

    @Test func titlesAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ShortcutAction.sendToCoordinator.title(bundle: english) == "Send to Coordinator")
        #expect(ShortcutAction.sendToCoordinator.title(bundle: vietnamese) == "Gửi cho agent tổng")
        #expect(HubHandoffText.menuItem(bundle: english) == "Send to Coordinator…")
        #expect(HubHandoffText.menuItem(bundle: vietnamese) == "Gửi cho agent tổng…")
    }

    @Test func exactlyOneMenuItemAfterResume() async throws {
        let items = try await MainMenuProbe.items(for: Self.key)
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try #require(items.first)
        #expect(item.title == HubHandoffText.menuItem())
        let resume = try #require(try await MainMenuProbe.items(key: "t", modifiers: [.control, .option, .command])
            .first)
        let menu = try #require(item.menu)
        #expect(menu === resume.menu)
        // Resume All AI Sessions (AUTORESUME) sits between Resume AI Session… and Send to Coordinator….
        #expect(menu.index(of: item) == menu.index(of: resume) + 2)
    }

    /// No project window, so no tab: the item is disabled, and its help says why.
    @Test func theMenuItemIsDisabledWithoutAProjectWindow() throws {
        let item = try MainMenuProbe.upToDateItem(for: Self.key)
        #expect(!item.isEnabled)
    }
}
