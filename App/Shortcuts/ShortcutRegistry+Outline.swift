import SwiftUI

/// The outline keys of the Files tree (FIXBASICS), fixed in every preset as in Finder and every `NSOutlineView`: →
/// opens the selected folder, ← closes it, or on a file or a closed folder selects the folder it is in.
extension ShortcutRegistry {
    static let expandTreeRow = Shortcut(key: KeyEquivalent.rightArrow.character, modifiers: [])
    static let collapseTreeRow = Shortcut(key: KeyEquivalent.leftArrow.character, modifiers: [])
    /// ⌘D on a tree row: Finder's Duplicate (BASICS3 F18). The Edit menu's Duplicate Line has the same key but is
    /// disabled unless an editor has the keyboard, so the key reaches the tree.
    static let duplicateTreeItem = Shortcut(key: "d", modifiers: [.command])
    /// ⌘C and ⌘V on a tree row: the Edit menu's Copy and Paste (BASICS3 F17), shown on the row menu's items (TREEMENU).
    static let copyTreeItem = Shortcut(key: "c", modifiers: [.command])
    static let pasteTreeItem = Shortcut(key: "v", modifiers: [.command])
    /// Space on a tree row: Finder's Quick Look (TREEQL); Space again closes the panel.
    static let quickLookTreeItem = Shortcut(key: KeyEquivalent.space.character, modifiers: [])
    /// ⌘↓ on a tree row: Finder's Open (ADR 2026-12-15 tree-command-down-opens): a folder opens, a file opens in a
    /// tab. View > Next Prompt has the same key but is enabled only while a terminal has the keyboard
    /// (`ShortcutContext.terminal`), so with the tree focused the key reaches the tree.
    static let openTreeItem = Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.command])
}
