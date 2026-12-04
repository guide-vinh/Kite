import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The conflict rule (FR-KEY-11): per preset no two bindings share a key in overlapping contexts and none uses a
/// reserved system key; `conflicts()` reports planted problems; contexts, the reserved list and AppKit's key
/// characters.
struct KeymapConflictTests {
    /// The conflict rule for each preset: no two bindings share a key in overlapping contexts, and no binding uses a
    /// reserved system key.
    @Test(arguments: KeymapPreset.allCases)
    func presetHasNoConflicts(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.conflicts().isEmpty, "\(preset): \(keymap.conflicts())")
    }

    /// The literal check behind `conflicts()`: per preset, the pairs that share a key are exactly the documented
    /// ⌘⌫ pair (tree and editor, disjoint contexts), and no binding is in the reserved list.
    @Test(arguments: KeymapPreset.allCases)
    func onlySharedKeyIsTheDocumentedCommandDeletePair(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let shared = Dictionary(grouping: keymap.bindings, by: \.shortcut).values.filter { $0.count > 1 }
        let expected: [[ShortcutAction]] = preset == .jetBrains ? [[.moveToTrash, .deleteLine]] : []
        #expect(shared.map { $0.map(\.action) } == expected)
        #expect(keymap.bindings.allSatisfy { !ShortcutRegistry.reservedSystemShortcuts.contains($0.shortcut) })
    }

    /// Mutation check: a planted duplicate in an overlapping context and a planted reserved key are reported.
    @Test func conflictsReportPlantedDuplicateAndReservedKey() {
        let commandO = Shortcut(key: "o", modifiers: [.command])
        let open = ShortcutBinding(action: .openFolder, shortcut: commandO, context: .global)
        let planted = ShortcutBinding(action: .quickOpen, shortcut: commandO, context: .editor)
        let quit = ShortcutBinding(
            action: .save, shortcut: Shortcut(key: "q", modifiers: [.command]), context: .global
        )
        let keymap = Keymap(preset: .jetBrains, bindings: [open, planted, quit])
        #expect(keymap.conflicts() == [.duplicate(open, planted), .reserved(quit)])
    }

    /// Mutation check on a real preset: JetBrains with one binding changed to another binding's key fails.
    @Test func plantedDuplicateInTheJetBrainsPresetIsReported() throws {
        let jetBrains = ShortcutRegistry.keymap(for: .jetBrains)
        let goToFile = try #require(jetBrains.bindings.first { $0.action == .quickOpen })
        let replaced = jetBrains.bindings.map { binding in
            binding.action == .findAction
                ? ShortcutBinding(action: .findAction, shortcut: goToFile.shortcut, context: binding.context)
                : binding
        }
        let conflicts = Keymap(preset: .jetBrains, bindings: replaced).conflicts()
        #expect(conflicts.count == 1)
        #expect(conflicts.first.map { conflict in
            if case let .duplicate(first, second) = conflict {
                return [first.action, second.action] == [.quickOpen, .findAction]
            }
            return false
        } == true)
    }

    /// The same key in two focus-local contexts (tree, editor) is no conflict; in one of them twice it is.
    @Test func disjointContextsDoNotConflict() {
        let key = Shortcut(key: KeyEquivalent.delete.character, modifiers: [.command])
        let tree = ShortcutBinding(action: .moveToTrash, shortcut: key, context: .fileTree)
        let editor = ShortcutBinding(action: .deleteLine, shortcut: key, context: .editor)
        #expect(Keymap(preset: .jetBrains, bindings: [tree, editor]).conflicts().isEmpty)
        let secondTree = ShortcutBinding(action: .renameItem, shortcut: key, context: .fileTree)
        #expect(Keymap(preset: .jetBrains, bindings: [tree, secondTree]).conflicts() == [.duplicate(tree, secondTree)])
    }

    @Test(arguments: [
        (ShortcutContext.global, ShortcutContext.global, true),
        (.global, .editor, true), (.editor, .global, true), (.global, .fileTree, true),
        (.editor, .editor, true), (.fileTree, .fileTree, true),
        (.editor, .fileTree, false), (.fileTree, .editor, false),
    ])
    func contextOverlap(first: ShortcutContext, second: ShortcutContext, expected: Bool) {
        #expect(first.overlaps(second) == expected)
    }

    /// The reserved list holds the system keys the brief names.
    @Test func reservedListHoldsTheSystemKeys() {
        let reserved = ShortcutRegistry.reservedSystemShortcuts
        for key in ["q", "h", "m", "c", "v", "x", "z", "a", "n", ","] {
            #expect(reserved.contains(Shortcut(key: Character(key), modifiers: [.command])), "⌘\(key)")
        }
        // ⌘` / ⇧⌘` are Next / Previous Project (CMDBACKTICK), no longer the system's window cycling.
        #expect(!reserved.contains(Shortcut(key: "`", modifiers: [.command])))
        #expect(!reserved.contains(Shortcut(key: "`", modifiers: [.shift, .command])))
        #expect(reserved.contains(Shortcut(key: "h", modifiers: [.option, .command])))
        #expect(reserved.contains(Shortcut(key: "z", modifiers: [.shift, .command])))
        #expect(reserved.contains(Shortcut(key: "\t", modifiers: [.command])))
    }

    /// Each preset has at most one binding per action, and every binding's context is the action's.
    @Test(arguments: KeymapPreset.allCases)
    func oneBindingPerActionWithItsContext(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(Set(keymap.bindings.map(\.action)).count == keymap.bindings.count)
        #expect(keymap.bindings.allSatisfy { $0.context == ShortcutRegistry.context(of: $0.action) })
        #expect(keymap.preset == preset)
    }

    @Test func focusLocalActionsHaveTheirContexts() {
        #expect(ShortcutRegistry.context(of: .renameItem) == .fileTree)
        #expect(ShortcutRegistry.context(of: .moveToTrash) == .fileTree)
        #expect(ShortcutRegistry.context(of: .moveToTrashAlternate) == .fileTree)
        #expect(ShortcutRegistry.context(of: .selectNextTabAlternate) == .editor)
        #expect(ShortcutRegistry.context(of: .selectPreviousTabAlternate) == .editor)
        #expect(ShortcutRegistry.context(of: .deleteLine) == .editor)
        #expect(ShortcutRegistry.context(of: .quickOpen) == .global)
    }

    @Test func defaultPresetIsJetBrains() {
        #expect(AppSettings.keymapPreset.defaultValue == .jetBrains)
        #expect(AppSettings.keymapPreset.name == "keymap.preset")
    }

    @Test func functionKeyCharactersAreAppKits() {
        #expect(ShortcutRegistry.functionKey6.unicodeScalars.first?.value == UInt32(NSF6FunctionKey))
        #expect(ShortcutRegistry.functionKey12.unicodeScalars.first?.value == UInt32(NSF12FunctionKey))
        #expect(Shortcut.functionKeyNumber(of: ShortcutRegistry.functionKey12) == 12)
        #expect(Shortcut.functionKeyNumber(of: ShortcutRegistry.functionKey6) == 6)
        #expect(Shortcut.functionKeyNumber(of: "a") == nil)
        #expect(Shortcut.functionKeyNumber(of: KeyEquivalent.upArrow.character) == nil)
    }
}
