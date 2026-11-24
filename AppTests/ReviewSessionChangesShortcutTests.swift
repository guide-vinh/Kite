import AppKit
@testable import Kite
import Testing

/// G2, FR-GIT-25: ⌃⌥⌘R "Review Session Changes", the same key in both presets, no conflict, not reserved, one Git menu
/// item, disabled without a project window, and localized.
@MainActor
struct ReviewSessionChangesShortcutTests {
    private static let key = Shortcut(key: "r", modifiers: [.control, .option, .command])

    @Test(arguments: KeymapPreset.allCases)
    func controlOptionCommandRInBothPresets(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .reviewSessionChanges) == Self.key)
        #expect(ShortcutRegistry.context(of: .reviewSessionChanges) == .global)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.reviewSessionChanges])
        #expect(keymap.conflicts().isEmpty)
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
    }

    @Test func titleIsLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ShortcutAction.reviewSessionChanges.title(bundle: english) == "Review Session Changes")
        #expect(ShortcutAction.reviewSessionChanges.title(bundle: vietnamese) == "Xem lại thay đổi của phiên")
    }

    @Test func exactlyOneMenuItemInTheGitMenu() async throws {
        let items = try await MainMenuProbe.items(for: Self.key)
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try #require(items.first)
        #expect(item.title == ShortcutAction.reviewSessionChanges.title())
        let branches = try #require(try await MainMenuProbe.items(key: "`", modifiers: [.control, .shift]).first)
        #expect(item.menu === branches.menu, "in the Git menu, with Branches…")
    }

    /// No project window, so no session: the item is disabled.
    @Test func theMenuItemIsDisabledWithoutAProjectWindow() throws {
        let item = try MainMenuProbe.upToDateItem(for: Self.key)
        #expect(!item.isEnabled)
    }
}
