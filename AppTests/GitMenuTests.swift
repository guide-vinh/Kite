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

    /// ⌥⌘S / ⌥⌘U (git spec line 73): free in both presets, in the Changes context, and on the menu items.
    @Test func bothPresetsBindStagingInTheChangesContext() {
        for preset in KeymapPreset.allCases {
            let keymap = ShortcutRegistry.keymap(for: preset)
            #expect(keymap.shortcut(for: .stageAll) == Shortcut(key: "s", modifiers: [.option, .command]), "\(preset)")
            #expect(
                keymap.shortcut(for: .unstageAll) == Shortcut(key: "u", modifiers: [.option, .command]),
                "\(preset)"
            )
            #expect(keymap.conflicts().isEmpty, "\(preset)")
        }
        for action in [ShortcutAction.stageAll, .unstageAll] {
            #expect(ShortcutRegistry.context(of: action) == .changes, "\(action)")
        }
    }

    @Test func theMenuItemsCarryTheirKeysAndWaitForTheListsFocus() async throws {
        let items = try await MainMenuProbe.allItems()
        let bindings: [(String.LocalizationValue, Shortcut)] = [
            ("git.menu.stageAll", ShortcutRegistry.stageAll), ("git.menu.unstageAll", ShortcutRegistry.unstageAll),
        ]
        for (key, shortcut) in bindings {
            let title = String(localized: key, table: "Git")
            let item = try #require(items.first { $0.title == title })
            #expect(item.keyEquivalent == shortcut.menuKeyEquivalent)
            #expect(item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == shortcut.modifierFlags)
            #expect(!item.isEnabled, "no Changes list has focus here")
        }
        let discard = String(localized: "git.menu.discard", table: "Git")
        #expect(try #require(items.first { $0.title == discard }).keyEquivalent.isEmpty, "⌫ stays the list's own key")
    }

    /// ⌘↩ belongs to the commit area and the cards: no menu item may take it from them.
    @Test func commandReturnIsBoundInBothPresetsAndIsNoMenuKey() async throws {
        for preset in KeymapPreset.allCases {
            let keymap = ShortcutRegistry.keymap(for: preset)
            #expect(keymap.shortcut(for: .commit) == ShortcutRegistry.commit, "\(preset)")
            #expect(keymap.conflicts().isEmpty, "\(preset)")
        }
        #expect(ShortcutRegistry.context(of: .commit) == .changes)
        let items = try await MainMenuProbe.items(key: ShortcutRegistry.commit.menuKeyEquivalent, modifiers: .command)
        #expect(items.isEmpty)
        let title = String(localized: "git.menu.commit", table: "Git")
        let item = try await #require(MainMenuProbe.allItems().first { $0.title == title })
        #expect(item.keyEquivalent.isEmpty)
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
        let titles = item.menu?.items.filter { !$0.isSeparatorItem }.map(\.title)
        #expect(titles == [
            title, String(localized: "git.menu.stageAll", table: "Git"),
            String(localized: "git.menu.unstageAll", table: "Git"), String(localized: "git.menu.commit", table: "Git"),
            String(localized: "git.menu.discard", table: "Git"),
            String(localized: "git.menu.reviewSession", table: "Git"), // G2.
            String(localized: "git.menu.removeWorktree", table: "Git"), // G5.
        ], "later rounds add theirs; no disabled placeholders")
        #expect(item.keyEquivalent == Self.branches.menuKeyEquivalent)
        #expect(item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == Self.branches.modifierFlags)
    }
}
