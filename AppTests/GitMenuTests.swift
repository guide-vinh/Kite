import AppKit
@testable import Kite
import Testing

/// The Git menu in the hosted app's real main menu, and ⌃⇧` as a real key event.
@MainActor
struct GitMenuTests {
    private static let branches = Shortcut(key: "`", modifiers: [.control, .shift])

    @Test func bothPresetsBindBranchesAndHaveNoConflict() {
        for preset in KeymapPreset.allCases {
            let keymap = ShortcutRegistry.keymap(for: preset)
            #expect(keymap.shortcut(for: .branches) == Self.branches, "\(preset)")
            #expect(keymap.conflicts().isEmpty, "\(preset)")
            #expect(ShortcutRegistry.context(of: .branches) == .global)
        }
    }

    @Test func theKeymapTableNamesTheAction() throws {
        #expect(try ShortcutAction.branches.title(bundle: LocalizationBundle.bundle(for: "en")) == "Branches…")
        #expect(try ShortcutAction.branches.title(bundle: LocalizationBundle.bundle(for: "vi")) == "Nhánh…")
    }

    @Test func theGitMenuHoldsBranchesWithItsKey() async throws {
        let title = String(localized: "git.branch.open", table: "Git")
        let items = try await MainMenuProbe.allItems().filter { $0.title == title }
        let item = try #require(items.first)
        #expect(items.count == 1)
        #expect(item.menu?.title == String(localized: "git.menu.title", table: "Git"))
        #expect(item.menu?.items.count == 1, "later rounds add theirs; no disabled placeholders")
        #expect(item.keyEquivalent == Self.branches.menuKeyEquivalent)
        #expect(item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == Self.branches.modifierFlags)
    }
}
