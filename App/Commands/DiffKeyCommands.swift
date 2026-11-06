import EditorKit
import SwiftUI

/// ⌥↓ / ⌥↑ on a diff: handled by the focused diff itself (EditorKit `EditorKeyCommand`) or, for the active diff tab, by
/// the Changes list (`direction`), keys from the current keymap. They exist only there, so the editor and the terminal
/// keep the same keys.
@MainActor
enum DiffKeyCommands {
    static func commands(for handle: DiffViewHandle, keymap: Keymap) -> [EditorKeyCommand] {
        [
            command(.nextDiffHunk, keymap: keymap) { handle.goToHunk(.next) },
            command(.previousDiffHunk, keymap: keymap) { handle.goToHunk(.previous) },
        ].compactMap(\.self)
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
