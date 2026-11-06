import EditorKit
@testable import Kite
import SwiftUI
import Testing

/// ⌥↓ / ⌥↑ in both presets, and only inside a diff.
@MainActor
struct DiffKeymapTests {
    @Test(arguments: KeymapPreset.allCases)
    func bothPresetsBindTheHunkKeys(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .nextDiffHunk) == Shortcut(
            key: KeyEquivalent.downArrow.character,
            modifiers: [.option]
        ))
        #expect(keymap.shortcut(for: .previousDiffHunk) == Shortcut(
            key: KeyEquivalent.upArrow.character,
            modifiers: [.option]
        ))
        #expect(ShortcutRegistry.context(of: .nextDiffHunk) == .diff)
        #expect(keymap.conflicts().isEmpty)
    }

    @Test func theContextOverlapsGlobalAndChangesKeys() {
        #expect(ShortcutContext.diff.overlaps(.global))
        #expect(!ShortcutContext.diff.overlaps(.editor))
        #expect(ShortcutContext.diff.overlaps(.changes), "the list takes the hunk keys too")
    }

    @Test(arguments: KeymapPreset.allCases)
    func theEditorHasNoSuchCommand(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let handle = DiffViewHandle()
        #expect(DiffKeyCommands.commands(for: handle, keymap: keymap).count == 2)
        let lines = EditorLineKeyCommands.commands(for: EditorBuffer(text: ""), keymap: keymap)
        let hunkKey = KeyEquivalent.downArrow.character
        #expect(!lines.contains { $0.key == hunkKey && $0.modifiers == [.option] })
    }
}
