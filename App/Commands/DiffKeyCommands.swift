import EditorKit
import SwiftUI

/// ⌥↓ / ⌥↑, and ⌥S / ⌥⌫ on the current hunk, on a diff: handled by the focused diff itself (EditorKit
/// `EditorKeyCommand`) or, for the active diff tab, by the Changes list (`direction`), keys from the current keymap.
/// They exist only there, so the editor and the terminal keep the same keys.
@MainActor
enum DiffKeyCommands {
    /// `onHunkKey` runs ⌥S and ⌥⌫ (HUNKS) on the current hunk; `nil`: a diff without hunk actions.
    static func commands(
        for handle: DiffViewHandle,
        keymap: Keymap,
        onHunkKey: (@MainActor @Sendable (DiffHunkKey) -> Void)? = nil
    ) -> [EditorKeyCommand] {
        var commands = [
            command(.nextDiffHunk, keymap: keymap) { handle.goToHunk(.next) },
            command(.previousDiffHunk, keymap: keymap) { handle.goToHunk(.previous) },
        ]
        if let onHunkKey {
            commands.append(command(.stageHunk, keymap: keymap) { onHunkKey(.stageOrUnstage) })
            commands.append(command(.discardHunk, keymap: keymap) { onHunkKey(.discard) })
        }
        return commands.compactMap(\.self)
    }

    /// The hunk key `key` and `modifiers` make in `keymap`, as `onKeyPress` reports them; `nil` for any other key.
    static func direction(
        key: KeyEquivalent, modifiers: EventModifiers, keymap: Keymap
    ) -> DiffHunkNavigator.Direction? {
        if keymap.shortcut(for: .nextDiffHunk)?.matches(key: key, modifiers: modifiers) == true {
            return .next
        }
        if keymap.shortcut(for: .previousDiffHunk)?.matches(key: key, modifiers: modifiers) == true {
            return .previous
        }
        return nil
    }

    private static func command(
        _ action: ShortcutAction,
        keymap: Keymap,
        perform: @escaping @MainActor @Sendable () -> Void
    ) -> EditorKeyCommand? {
        keymap.shortcut(for: action).map { shortcut in
            EditorKeyCommand(key: shortcut.key, modifiers: shortcut.modifierFlags, action: perform)
        }
    }
}
