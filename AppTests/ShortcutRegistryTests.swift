import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The registry's keys per preset (the step-2 to step-22 checks, now run for each preset where the key is the same in
/// both, and for Kite classic where it differs) and the conversions to SwiftUI and AppKit. Conflicts:
/// `KeymapConflictTests`; the full preset tables: `KeymapPresetTableTests`.
struct ShortcutRegistryTests {
    private static let classic = ShortcutRegistry.keymap(for: .kiteClassic)
    private static let jetBrains = ShortcutRegistry.keymap(for: .jetBrains)

    /// The actions bound to `shortcut` in `keymap`.
    private static func actions(_ keymap: Keymap, _ shortcut: Shortcut) -> [ShortcutAction] {
        keymap.bindings.filter { $0.shortcut == shortcut }.map(\.action)
    }

    /// Unique per preset, except JetBrains' documented ⌘⌫ pair (Move to Trash in the tree, Delete Line in the
    /// editor; disjoint contexts).
    @Test(arguments: KeymapPreset.allCases)
    func noTwoActionsShareAKeyCombination(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let documentedPairs = preset == .jetBrains ? 1 : 0
        #expect(Set(keymap.bindings.map(\.shortcut)).count == keymap.bindings.count - documentedPairs)
    }

    @Test(arguments: KeymapPreset.allCases)
    func commandOOpensFolder(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let commandO = Shortcut(key: "o", modifiers: [.command])
        #expect(keymap.shortcut(for: .openFolder) == commandO)
        #expect(Self.actions(keymap, commandO) == [.openFolder])
    }

    @Test(arguments: KeymapPreset.allCases)
    func commandTOpensTerminalTab(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let commandT = Shortcut(key: "t", modifiers: [.command])
        #expect(keymap.shortcut(for: .newTerminalTab) == commandT)
        #expect(Self.actions(keymap, commandT) == [.newTerminalTab])
    }

    @Test(arguments: KeymapPreset.allCases)
    func commandWClosesTerminalTab(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let commandW = Shortcut(key: "w", modifiers: [.command])
        #expect(keymap.shortcut(for: .closeTerminalTab) == commandW)
        #expect(Self.actions(keymap, commandW) == [.closeTerminalTab])
    }

    /// Kite classic: Return renames; both presets: ⌘⌫ moves to the Trash (JetBrains: ⇧F6 renames, see
    /// `KeymapPresetTableTests`).
    @Test func returnRenamesAndCommandDeleteTrashes() throws {
        let rename = try #require(Self.classic.shortcut(for: .renameItem))
        #expect(rename.keyEquivalent == .return)
        #expect(rename.modifiers.isEmpty)
        for keymap in [Self.classic, Self.jetBrains] {
            let trash = try #require(keymap.shortcut(for: .moveToTrash))
            #expect(trash.keyboardShortcut.key == .delete)
            #expect(trash.keyboardShortcut.modifiers == .command)
        }
    }

    @Test(arguments: KeymapPreset.allCases)
    func commandSSavesAndIsUnique(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let commandS = Shortcut(key: "s", modifiers: [.command])
        #expect(keymap.shortcut(for: .save) == commandS)
        #expect(Self.actions(keymap, commandS) == [.save])
    }

    @Test(arguments: KeymapPreset.allCases)
    func commandFFindsAndIsUnique(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let commandF = Shortcut(key: "f", modifiers: [.command])
        #expect(keymap.shortcut(for: .find) == commandF)
        #expect(Self.actions(keymap, commandF) == [.find])
    }

    /// Kite classic: Find Next ⌘G, Find Previous ⇧⌘G and Use Selection for Find ⌘E, each used by exactly one action.
    @Test(arguments: [
        (ShortcutAction.findNext, Shortcut(key: "g", modifiers: [.command])),
        (ShortcutAction.findPrevious, Shortcut(key: "g", modifiers: [.command, .shift])),
        (ShortcutAction.useSelectionForFind, Shortcut(key: "e", modifiers: [.command])),
    ])
    func findShortcutsAreTheSystemOnesAndUnique(action: ShortcutAction, expected: Shortcut) {
        #expect(Self.classic.shortcut(for: action) == expected)
        #expect(Self.actions(Self.classic, expected) == [action])
    }

    /// Show Next / Previous Tab: ⇧⌘] / ⇧⌘[ (menu) and ⌃Tab / ⌃⇧Tab (handled by the focused editor), the same and
    /// unique in both presets.
    @Test(arguments: [
        (ShortcutAction.selectNextTab, Shortcut(key: "]", modifiers: [.command, .shift])),
        (ShortcutAction.selectPreviousTab, Shortcut(key: "[", modifiers: [.command, .shift])),
        (ShortcutAction.selectNextTabAlternate, Shortcut(key: "\t", modifiers: [.control])),
        (ShortcutAction.selectPreviousTabAlternate, Shortcut(key: "\t", modifiers: [.control, .shift])),
    ])
    func tabSwitchingShortcutsAreUnique(action: ShortcutAction, expected: Shortcut) {
        for keymap in [Self.classic, Self.jetBrains] {
            #expect(keymap.shortcut(for: action) == expected)
            #expect(Self.actions(keymap, expected) == [action])
        }
    }

    /// Go to File (Kite classic ⌘P, JetBrains ⇧⌘O) and Find in Files ⇧⌘F, each used by exactly one action.
    @Test(arguments: [
        (KeymapPreset.kiteClassic, ShortcutAction.quickOpen, Shortcut(key: "p", modifiers: [.command])),
        (.kiteClassic, .findInFiles, Shortcut(key: "f", modifiers: [.command, .shift])),
        (.jetBrains, .quickOpen, Shortcut(key: "o", modifiers: [.command, .shift])),
        (.jetBrains, .findInFiles, Shortcut(key: "f", modifiers: [.command, .shift])),
    ])
    func searchShortcutsAreUnique(preset: KeymapPreset, action: ShortcutAction, expected: Shortcut) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: action) == expected)
        #expect(Self.actions(keymap, expected) == [action])
    }

    @Test func appKitModifierFlagsMatchTheModifiers() throws {
        let previous = try #require(Self.classic.shortcut(for: .selectPreviousTabAlternate))
        #expect(previous.modifierFlags == [.control, .shift])
        #expect(Self.classic.shortcut(for: .openFolder)?.modifierFlags == .command)
        #expect(Self.jetBrains.shortcut(for: .codeFontBigger)?.modifierFlags == [.control, .shift])
    }

    @Test func convertsToSwiftUIKeyboardShortcut() throws {
        let shortcut = try #require(Self.classic.shortcut(for: .openFolder)).keyboardShortcut
        #expect(shortcut.key.character == "o")
        #expect(shortcut.modifiers == .command)
        let terminal = try #require(Self.jetBrains.shortcut(for: .showTerminalToolWindow)).keyboardShortcut
        #expect(terminal.key.character == ShortcutRegistry.functionKey12)
        #expect(terminal.modifiers == .option)
    }

    /// `matches` compares the key and ⌘⇧⌥⌃ only (Caps Lock and the numeric-pad flag of arrows are ignored).
    @Test func keyPressMatchingIgnoresCapsLockAndNumericPadFlags() throws {
        let rename = try #require(Self.jetBrains.shortcut(for: .renameItem))
        let f6 = KeyEquivalent(ShortcutRegistry.functionKey6)
        #expect(rename.matches(key: f6, modifiers: [.shift, .capsLock]))
        #expect(!rename.matches(key: f6, modifiers: []))
        #expect(!rename.matches(key: f6, modifiers: [.shift, .command]))
        let moveUp = try #require(Self.jetBrains.shortcut(for: .moveLineUp))
        #expect(moveUp.matches(key: .upArrow, modifiers: [.option, .shift, .numericPad]))
    }
}
