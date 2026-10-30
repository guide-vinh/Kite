@testable import Kite
import SwiftUI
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

    @Test func commandTOpensTerminalTab() {
        let commandT = Shortcut(key: "t", modifiers: [.command])
        #expect(ShortcutRegistry.shortcut(for: .newTerminalTab) == commandT)
        #expect(ShortcutAction.allCases.filter { ShortcutRegistry.shortcut(for: $0) == commandT } == [.newTerminalTab])
    }

    @Test func commandWClosesTerminalTab() {
        let commandW = Shortcut(key: "w", modifiers: [.command])
        #expect(ShortcutRegistry.shortcut(for: .closeTerminalTab) == commandW)
        #expect(ShortcutAction.allCases
            .filter { ShortcutRegistry.shortcut(for: $0) == commandW } == [.closeTerminalTab])
    }

    @Test func returnRenamesAndCommandDeleteTrashes() {
        let rename = ShortcutRegistry.shortcut(for: .renameItem)
        #expect(rename.keyEquivalent == .return)
        #expect(rename.modifiers.isEmpty)
        let trash = ShortcutRegistry.shortcut(for: .moveToTrash)
        #expect(trash.keyboardShortcut.key == .delete)
        #expect(trash.keyboardShortcut.modifiers == .command)
    }

    @Test func commandSSavesAndIsUnique() {
        let commandS = Shortcut(key: "s", modifiers: [.command])
        #expect(ShortcutRegistry.shortcut(for: .save) == commandS)
        #expect(ShortcutAction.allCases.filter { ShortcutRegistry.shortcut(for: $0) == commandS } == [.save])
    }

    @Test func commandFFindsAndIsUnique() {
        let commandF = Shortcut(key: "f", modifiers: [.command])
        #expect(ShortcutRegistry.shortcut(for: .find) == commandF)
        #expect(ShortcutAction.allCases.filter { ShortcutRegistry.shortcut(for: $0) == commandF } == [.find])
    }

    @Test func convertsToSwiftUIKeyboardShortcut() {
        let shortcut = ShortcutRegistry.shortcut(for: .openFolder).keyboardShortcut
        #expect(shortcut.key.character == "o")
        #expect(shortcut.modifiers == .command)
    }
}
