import SwiftUI

/// The keys the focused file tree list handles itself (`FileTreeView.onKeyPress`), from the current keymap: Rename
/// (Return in Kite classic, ⇧F6 in JetBrains) and the second Move to Trash key (⌫ in JetBrains). ⌘⌫ is the File
/// menu's Move to Trash, not one of these.
enum FileTreeKeyAction: Equatable, Sendable {
    case rename
    case moveToTrash

    /// The keys to listen for in `keymap` (bound actions only).
    static func keys(in keymap: Keymap) -> Set<KeyEquivalent> {
        Set([ShortcutAction.renameItem, .moveToTrashAlternate].flatMap { keymap.shortcut(for: $0)?.pressedKeys ?? [] })
    }

    /// The tree action of a key press, or `nil` when the press is not one of the tree's keys in `keymap`.
    static func action(key: KeyEquivalent, modifiers: EventModifiers, keymap: Keymap) -> FileTreeKeyAction? {
        if keymap.shortcut(for: .renameItem)?.matches(key: key, modifiers: modifiers) == true {
            return .rename
        }
        if keymap.shortcut(for: .moveToTrashAlternate)?.matches(key: key, modifiers: modifiers) == true {
            return .moveToTrash
        }
        return nil
    }
}
