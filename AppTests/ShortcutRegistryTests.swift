@testable import Kite
import Testing

struct ShortcutRegistryTests {
    @Test func noTwoActionsShareAKeyCombination() {
        let shortcuts = ShortcutAction.allCases.map(ShortcutRegistry.shortcut(for:))
        #expect(Set(shortcuts).count == ShortcutAction.allCases.count)
    }

    @Test func commandOOpensFolder() {
        let commandO = Shortcut(key: "o", modifiers: [.command])
        #expect(ShortcutRegistry.shortcut(for: .openFolder) == commandO)
        let actions = ShortcutAction.allCases.filter { ShortcutRegistry.shortcut(for: $0) == commandO }
        #expect(actions == [.openFolder])
    }

    @Test func convertsToSwiftUIKeyboardShortcut() {
        let shortcut = ShortcutRegistry.shortcut(for: .openFolder).keyboardShortcut
        #expect(shortcut.key.character == "o")
        #expect(shortcut.modifiers == .command)
    }
}
