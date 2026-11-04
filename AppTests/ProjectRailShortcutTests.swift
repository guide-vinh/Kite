import AppKit
@testable import Kite
import Testing

/// ⌥⌘1…⌥⌘9 "Go to Project N": in `ShortcutRegistry`, unique among every Kite shortcut, and one Window menu item each in
/// the hosted app's real main menu (so AppKit offers them to the menu before the terminal, which declines them:
/// `TerminalProjectKeyEquivalentTests` in TerminalKit). ⌘` is not a Kite shortcut (the system's window cycling).
@MainActor
struct ProjectRailShortcutTests {
    @Test func goToProjectShortcutsAreOptionCommandDigits() {
        #expect(ShortcutAction.goToProjectActions.count == 9)
        for (offset, action) in ShortcutAction.goToProjectActions.enumerated() {
            let slot = offset + 1
            #expect(ShortcutAction.goToProject(slot: slot) == action)
            #expect(ShortcutRegistry.shortcut(for: action)
                == Shortcut(key: Character(String(slot)), modifiers: [.option, .command]))
        }
        #expect(ShortcutAction.goToProject(slot: 0) == nil)
        #expect(ShortcutAction.goToProject(slot: 10) == nil)
    }

    @Test func goToProjectShortcutsAreUniqueAmongAllShortcuts() {
        let all = ShortcutAction.allCases.map(ShortcutRegistry.shortcut(for:))
        #expect(Set(all).count == all.count)
        for action in ShortcutAction.goToProjectActions {
            let shortcut = ShortcutRegistry.shortcut(for: action)
            #expect(ShortcutAction.allCases.filter { ShortcutRegistry.shortcut(for: $0) == shortcut } == [action])
        }
    }

    @Test func commandBacktickStaysTheSystems() {
        let backtick = Shortcut(key: "`", modifiers: [.command])
        #expect(!ShortcutAction.allCases.contains { ShortcutRegistry.shortcut(for: $0) == backtick })
    }

    @Test func popoverKeyCapsComeFromTheRegistry() {
        let text = ShortcutRegistry.shortcut(for: .goToProject2).displayText(
            bundle: Bundle.main, locale: Locale(identifier: "en")
        )
        #expect(text == "⌥⌘2")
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
