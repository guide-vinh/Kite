import SwiftUI

/// The keys the focused file tree list handles itself (`FileTreeView.onKeyPress`), from the current keymap: Rename
/// (Return in Kite classic, ⇧F6 in JetBrains) and the second Move to Trash key (⌫ in JetBrains); and the fixed outline
/// keys → and ← (`ShortcutRegistry.expandTreeRow`, FIXBASICS), Finder's Duplicate ⌘D (BASICS3) and Open ⌘↓, and ⌘V when the
/// Edit menu's Paste is off (`paste`). ⌘⌫ is the File menu's Move to Trash, not one of these. Space is Quick Look (`ShortcutRegistry.quickLookTreeItem`, TREEQL); what it
/// does is `FileTreeSpaceDecision`'s call.
enum FileTreeKeyAction: Equatable, Sendable {
    case rename
    case moveToTrash
    /// → : opens the selected folder.
    case expand
    /// ← : closes the selected folder, or selects the folder of a file or a closed folder.
    case collapse
    /// ⌘D: copies the selected row beside itself ("notes copy.txt").
    case duplicate
    /// Space: Quick Look on the selected row, or closes the panel.
    case quickLook
    /// ⌘↓: opens the selected row, as in Finder (a folder opens, a file opens in a tab).
    case open
    /// ⌘V reaching the list: the Edit menu's Paste is off because it looks only at the general pasteboard
    /// (`onPasteCommand(of: [.fileURL])`), while the tree copies to the live-check copy's named pasteboard
    /// (`AppEnvironment.clipboardName`). The key still pastes what the tree's ⌘C copied (FLAKE0120, K08).
    case paste

    /// The keys to listen for in `keymap` (bound actions only, and the outline keys).
    static func keys(in keymap: Keymap) -> Set<KeyEquivalent> {
        let bound = [ShortcutAction.renameItem, .moveToTrashAlternate].flatMap {
            keymap.shortcut(for: $0)?.pressedKeys ?? []
        }
        let fixed = [
            ShortcutRegistry.expandTreeRow, ShortcutRegistry.collapseTreeRow, ShortcutRegistry.duplicateTreeItem,
            ShortcutRegistry.quickLookTreeItem, ShortcutRegistry.openTreeItem, ShortcutRegistry.pasteTreeItem,
        ].flatMap(\.pressedKeys)
        return Set(bound + fixed)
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
        if ShortcutRegistry.duplicateTreeItem.matches(key: key, modifiers: modifiers) {
            return .duplicate
        }
        if ShortcutRegistry.quickLookTreeItem.matches(key: key, modifiers: modifiers) {
            return .quickLook
        }
        if ShortcutRegistry.openTreeItem.matches(key: key, modifiers: modifiers) {
            return .open
        }
        if ShortcutRegistry.pasteTreeItem.matches(key: key, modifiers: modifiers) {
            return .paste
        }
        return nil
    }
}
