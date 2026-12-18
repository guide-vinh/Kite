@testable import Kite
import SwiftUI
import Testing

/// Settings → Keymap: the preset setting (default, persistence, live keymap) and the table rows (names, "None",
/// fixed keys, search by name in the app's language and by shortcut text).
@MainActor
struct KeymapSettingsViewModelTests {
    private let english = Locale(identifier: "en_US")

    private func viewModel(language: String = "en", store: FakeSettingsStore = FakeSettingsStore()) throws
        -> KeymapSettingsViewModel
    {
        try KeymapSettingsViewModel(store: store, bundle: LocalizationBundle.bundle(for: language), locale: english)
    }

    @Test func defaultsToJetBrains() throws {
        let model = try viewModel()
        #expect(model.preset == .jetBrains)
        #expect(model.keymap == ShortcutRegistry.keymap(for: .jetBrains))
    }

    @Test func readsTheStoredPreset() throws {
        let store = FakeSettingsStore()
        store.set(KeymapPreset.kiteClassic, for: AppSettings.keymapPreset)
        let model = try viewModel(store: store)
        #expect(model.preset == .kiteClassic)
        #expect(model.keymap.shortcut(for: .quickOpen) == Shortcut(key: "p", modifiers: [.command]))
    }

    /// Choosing a preset persists it and swaps the keymap at once; a second model over the same store (another
    /// launch) starts with it.
    @Test func changingThePresetPersistsAndUpdatesTheKeymap() throws {
        let store = FakeSettingsStore()
        let model = try viewModel(store: store)
        model.preset = .kiteClassic
        #expect(store.value(for: AppSettings.keymapPreset) == .kiteClassic)
        #expect(model.keymap.preset == .kiteClassic)
        #expect(model.keymap.shortcut(for: .useSelectionForFind) == Shortcut(key: "e", modifiers: [.command]))
        #expect(try viewModel(store: store).preset == .kiteClassic)
        model.preset = .jetBrains
        #expect(model.keymap.shortcut(for: .useSelectionForFind) == nil)
    }

    /// Every action has a row in `ShortcutAction` order, then the fixed ⌘, Settings… and ⇧⇧ Search Everywhere rows.
    @Test func rowsListEveryActionThenTheFixedKeys() throws {
        let rows = try viewModel().rows
        #expect(rows.count == ShortcutAction.allCases.count + FixedShortcut.allCases.count)
        #expect(rows.prefix(ShortcutAction.allCases.count).map(\.kind) == ShortcutAction.allCases.map { .action($0) })
        let fixed = Array(rows.suffix(2))
        #expect(fixed.map(\.kind) == [.fixed(.settings), .fixed(.searchEverywhere)])
        let allFixed = fixed.allSatisfy(\.isFixed)
        #expect(allFixed)
        #expect(fixed.map(\.title) == ["Settings…", "Search Everywhere"])
        #expect(fixed.map(\.shortcutText) == ["⌘,", "⇧⇧"])
        #expect(rows.dropLast(2).allSatisfy { !$0.isFixed })
    }

    /// ⇧⇧ is listed in both presets and in Vietnamese ("Tìm mọi nơi").
    @Test func searchEverywhereIsAFixedRowInBothPresets() throws {
        let vi = try LocalizationBundle.bundle(for: "vi")
        for preset in KeymapPreset.allCases {
            let rows = KeymapTable.rows(for: ShortcutRegistry.keymap(for: preset), bundle: vi)
            let row = try #require(rows.first { $0.kind == .fixed(.searchEverywhere) })
            #expect(row.title == "Tìm mọi nơi", "\(preset)")
            #expect(row.shortcutText == "⇧⇧", "\(preset)")
            #expect(!row.isUnbound)
        }
        #expect(FixedShortcut.searchEverywhere.shortcut == nil)
    }

    @Test func unboundActionsReadNone() throws {
        let rows = try viewModel().rows
        let useSelection = try #require(rows.first { $0.kind == .action(.useSelectionForFind) })
        #expect(useSelection.isUnbound)
        #expect(useSelection.shortcutText == "None")
        let terminal = try #require(rows.first { $0.kind == .action(.showTerminalToolWindow) })
        #expect(terminal.shortcutText == "⌥F12")
        #expect(terminal.title == "Terminal Tool Window")
        #expect(!terminal.isUnbound)
    }

    @Test func everyActionHasADistinctNameInBothLanguages() throws {
        for language in ["en", "vi"] {
            let rows = try viewModel(language: language).rows
            let titles = rows.map(\.title)
            #expect(Set(titles).count == titles.count, "\(language)")
            #expect(titles.allSatisfy { !$0.isEmpty && !$0.hasPrefix("settings.keymap") }, "\(language)")
        }
        let vietnamese = try viewModel(language: "vi").rows
        #expect(vietnamese.first { $0.kind == .action(.goToLine) }?.title == "Đi tới dòng…")
        #expect(vietnamese.first { $0.kind == .action(.useSelectionForFind) }?.shortcutText == "Không có")
    }

    @Test func searchFiltersByNameInTheAppLanguage() throws {
        let english = try viewModel()
        english.searchText = "line"
        #expect(Set(english.rows.map(\.kind)) == [
            .action(.goToLine), .action(.deleteLine), .action(.toggleLineComment), .action(.duplicateLine),
            .action(.moveLineUp), .action(.moveLineDown),
        ])
        let vietnamese = try viewModel(language: "vi")
        vietnamese.searchText = "dong" // Diacritic-insensitive: matches "dòng".
        #expect(vietnamese.rows.contains { $0.kind == .action(.goToLine) })
        vietnamese.searchText = "line"
        #expect(vietnamese.rows.isEmpty, "Vietnamese names only")
    }

    @Test func searchFiltersByShortcutText() throws {
        let model = try viewModel()
        model.searchText = "F12"
        #expect(model.rows.map(\.kind) == [.action(.showTerminalToolWindow)])
        model.searchText = "⇧⌘O"
        #expect(model.rows.map(\.kind) == [.action(.quickOpen)])
        model.searchText = "none"
        #expect(model.rows.isEmpty, "the None text of unbound actions is not a shortcut")
        model.searchText = "  "
        #expect(model.rows.count == ShortcutAction.allCases.count + FixedShortcut.allCases.count)
    }

    @Test func presetNamesAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(KeymapPreset.jetBrains.displayName(bundle: english) == "JetBrains (macOS)")
        #expect(KeymapPreset.kiteClassic.displayName(bundle: english) == "Kite classic")
        #expect(KeymapPreset.kiteClassic.displayName(bundle: vietnamese) == "Kite cổ điển")
    }

    /// The tree's own keys follow the preset: Return renames in Kite classic, ⇧F6 in JetBrains (where Return does
    /// nothing), and ⌫ alone trashes only in JetBrains. → and ← (open and close a folder, FIXBASICS, FR-TREE-01) are the
    /// tree's keys in both presets (`FileTreeOutlineTests`), and so is Finder's Duplicate ⌘D (BASICS3,
    /// FR-TREE-27).
    @Test func fileTreeKeysFollowThePreset() {
        let classic = ShortcutRegistry.keymap(for: .kiteClassic)
        let jetBrains = ShortcutRegistry.keymap(for: .jetBrains)
        let f6 = KeyEquivalent(ShortcutRegistry.functionKey6)
        #expect(FileTreeKeyAction.action(key: .return, modifiers: [], keymap: classic) == .rename)
        #expect(FileTreeKeyAction.action(key: .return, modifiers: [], keymap: jetBrains) == nil)
        #expect(FileTreeKeyAction.action(key: f6, modifiers: [.shift, .capsLock], keymap: jetBrains) == .rename)
        #expect(FileTreeKeyAction.action(key: f6, modifiers: [], keymap: jetBrains) == nil)
        #expect(FileTreeKeyAction.action(key: .delete, modifiers: [], keymap: jetBrains) == .moveToTrash)
        #expect(FileTreeKeyAction.action(key: .delete, modifiers: [], keymap: classic) == nil)
        #expect(FileTreeKeyAction.action(key: .delete, modifiers: .command, keymap: jetBrains) == nil, "⌘⌫ is the menu")
        #expect(FileTreeKeyAction.action(key: "d", modifiers: .command, keymap: classic) == .duplicate)
        #expect(FileTreeKeyAction.action(key: "d", modifiers: .command, keymap: jetBrains) == .duplicate)
        #expect(FileTreeKeyAction.action(key: "d", modifiers: [], keymap: classic) == nil, "only ⌘D duplicates")
        #expect(FileTreeKeyAction.action(key: .space, modifiers: [], keymap: classic) == .quickLook)
        #expect(FileTreeKeyAction.action(key: .space, modifiers: [], keymap: jetBrains) == .quickLook)
        #expect(FileTreeKeyAction.keys(in: classic) == [.return, .rightArrow, .leftArrow, "d", .space, .downArrow, "v"])
        #expect(FileTreeKeyAction.action(key: Shortcut.pressedDelete, modifiers: [], keymap: jetBrains) == .moveToTrash)
        #expect(
            FileTreeKeyAction.keys(in: jetBrains)
                == [f6, .delete, Shortcut.pressedDelete, .rightArrow, .leftArrow, "d", .space, .downArrow, "v"]
        )
    }

    /// An unbound editor-local key adds no key command.
    @Test func unboundEditorKeyAddsNoCommand() {
        let fixture = EditorTabsFixture()
        let commands = EditorTabKeyCommands.commands(
            for: fixture.tabs,
            keymap: Keymap(preset: .jetBrains, bindings: [])
        )
        #expect(commands.isEmpty)
    }
}
