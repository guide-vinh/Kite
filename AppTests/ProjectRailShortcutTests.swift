import AppKit
@testable import Kite
import Testing

/// ⌥⌘1…⌥⌘9 "Go to Project N": the same keys in both keymap presets (context global), unique among every binding of
/// the preset, and one Window menu item each in the hosted app's real main menu (so AppKit offers them to the menu
/// before the terminal, which declines them: `TerminalProjectKeyEquivalentTests` in TerminalKit). ⌘` / ⇧⌘` are Next /
/// Previous Project (`ProjectCycleTests`).
@MainActor
struct ProjectRailShortcutTests {
    @Test(arguments: KeymapPreset.allCases)
    func goToProjectShortcutsAreOptionCommandDigits(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(ShortcutAction.goToProjectActions.count == 9)
        for (offset, action) in ShortcutAction.goToProjectActions.enumerated() {
            let slot = offset + 1
            #expect(ShortcutAction.goToProject(slot: slot) == action)
            let expected = Shortcut(key: Character(String(slot)), modifiers: [.option, .command])
            #expect(keymap.shortcut(for: action) == expected, "\(preset) \(slot)")
            #expect(ShortcutRegistry.context(of: action) == .global)
        }
        #expect(ShortcutAction.goToProject(slot: 0) == nil)
        #expect(ShortcutAction.goToProject(slot: 10) == nil)
    }

    @Test(arguments: KeymapPreset.allCases)
    func goToProjectShortcutsAreUniqueInThePreset(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        for action in ShortcutAction.goToProjectActions {
            let shortcut = keymap.shortcut(for: action)
            #expect(keymap.bindings.filter { $0.shortcut == shortcut }.map(\.action) == [action], "\(preset)")
        }
    }

    @Test(arguments: KeymapPreset.allCases)
    func commandBacktickIsNextProject(preset: KeymapPreset) {
        let backtick = Shortcut(key: "`", modifiers: [.command])
        let bound = ShortcutRegistry.keymap(for: preset).bindings.filter { $0.shortcut == backtick }
        #expect(bound.map(\.action) == [.nextProject])
    }

    @Test func popoverKeyCapsComeFromTheKeymap() throws {
        let shortcut = try #require(ShortcutRegistry.keymap(for: .jetBrains).shortcut(for: .goToProject2))
        #expect(shortcut.displayText(bundle: Bundle.main, locale: Locale(identifier: "en")) == "⌥⌘2")
    }

    /// One item per ⌥⌘digit in the real main menu, all in one menu, disabled without a project window.
    @Test func eachGoToProjectKeyHasExactlyOneMenuItem() async throws {
        var menus: [NSMenu] = []
        for slot in ProjectShortcutSlot.all {
            let items = try await MainMenuProbe.items(key: String(slot), modifiers: [.option, .command])
            #expect(items.count == 1, "⌥⌘\(slot): \(items.map(\.title))")
            if let menu = items.first?.menu {
                menus.append(menu)
            }
        }
        #expect(menus.count == 9)
        #expect(menus.allSatisfy { $0 === menus.first })
    }
}
