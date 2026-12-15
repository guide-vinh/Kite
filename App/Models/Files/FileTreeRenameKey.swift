import AppKit

/// Whether a key-down is the keymap's Rename key (Return in Kite classic, ⇧F6 in JetBrains) for the focused Files
/// tree, seen before the window handles it (`FileTreeRenameKeyCatcher`). Pure.
///
/// Return never reached the list's `onKeyPress` on a real keyboard (hosted rows TREEQL Q00, run 49527660411 on
/// 54d1e4eb and run 49524721539 on e64a26c9: the row stayed selected, the tree kept the keyboard, no sheet), while
/// Space, in the same handler, did. So the Rename key is taken before the window sends it on.
enum FileTreeRenameKey {
    /// The state around the key press.
    struct Context: Equatable {
        /// The tree list has keyboard focus (its `@FocusState`).
        var isTreeFocused: Bool
        /// The event is for the tree's window.
        var isTreeWindow: Bool
        /// A sheet is attached to that window (the name sheet, the trash alert): the key is the sheet's.
        var hasSheet: Bool
    }

    /// The modifiers compared; Caps Lock, Fn and the numeric-pad flag are ignored.
    private static let comparedModifiers: NSEvent.ModifierFlags = [.command, .shift, .option, .control]

    /// Whether the press of `characters` (without modifiers) with `modifierFlags` is the Rename key of `keymap`.
    static func isRenameKey(characters: String?, modifierFlags: NSEvent.ModifierFlags, keymap: Keymap) -> Bool {
        guard let shortcut = keymap.shortcut(for: .renameItem), let characters else {
            return false
        }
        return characters == String(shortcut.key)
            && modifierFlags.intersection(comparedModifiers) == shortcut.modifierFlags.intersection(comparedModifiers)
    }

    /// Whether the tree takes the press as Rename: its key, the tree focused, in the tree's window, no sheet open.
    static func catches(
        characters: String?,
        modifierFlags: NSEvent.ModifierFlags,
        keymap: Keymap,
        context: Context
    ) -> Bool {
        context.isTreeFocused && context.isTreeWindow && !context.hasSheet
            && isRenameKey(characters: characters, modifierFlags: modifierFlags, keymap: keymap)
    }
}
