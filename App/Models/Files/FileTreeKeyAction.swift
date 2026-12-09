import SwiftUI

/// The keys the focused file tree list handles itself (`FileTreeView.onKeyPress`), from the current keymap: Rename
/// (Return in Kite classic, ⇧F6 in JetBrains) and the second Move to Trash key (⌫ in JetBrains); and the fixed outline
/// keys → and ← (`ShortcutRegistry.expandTreeRow`, FIXBASICS). ⌘⌫ is the File menu's Move to Trash, not one of these.
enum FileTreeKeyAction: Equatable, Sendable {
    case rename
    case moveToTrash
    /// → : opens the selected folder.
    case expand
    /// ← : closes the selected folder, or selects the folder of a file or a closed folder.
    case collapse

    /// The keys to listen for in `keymap` (bound actions only, and the outline keys).
    static func keys(in keymap: Keymap) -> Set<KeyEquivalent> {
        let bound = [ShortcutAction.renameItem, .moveToTrashAlternate].flatMap {
            keymap.shortcut(for: $0)?.pressedKeys ?? []
        }
        return Set(bound + ShortcutRegistry.expandTreeRow.pressedKeys + ShortcutRegistry.collapseTreeRow.pressedKeys)
    }

    /// The tree action of a key press, or `nil` when the press is not one of the tree's keys in `keymap`.
    static func action(key: KeyEquivalent, modifiers: EventModifiers, keymap: Keymap) -> FileTreeKeyAction? {
        if keymap.shortcut(for: .renameItem)?.matches(key: key, modifiers: modifiers) == true {
            return .rename
        }
        if keymap.shortcut(for: .moveToTrashAlternate)?.matches(key: key, modifiers: modifiers) == true {
            return .moveToTrash
        }
        if ShortcutRegistry.expandTreeRow.matches(key: key, modifiers: modifiers) {
            return .expand
        }
        if ShortcutRegistry.collapseTreeRow.matches(key: key, modifiers: modifiers) {
            return .collapse
        }
        return nil
    }
}
