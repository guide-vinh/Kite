import SwiftUI

/// One command of the file tree / Changes context menu.
enum FileContextAction: CaseIterable, Sendable, Hashable {
    case newFile
    case newFolder
    case revealInFinder
    case openWithDefaultApp
    /// Finder's Quick Look: the system panel on the row (TREEQL; Space in the tree does the same).
    case quickLook
    case openTerminalHere
    /// Finder's Copy, Paste and Duplicate: what ⌘C, ⌘V and ⌘D do in the tree (FR-TREE-27), on the clicked row.
    case copy
    case paste
    case duplicate
    case copyPath
    case copyRelativePath
    case rename
    case moveToTrash

    /// The menu title, in the macOS wording.
    var title: LocalizedStringKey {
        switch self {
        case .newFile: "contextMenu.newFile"
        case .newFolder: "contextMenu.newFolder"
        case .revealInFinder: "contextMenu.revealInFinder"
        case .openWithDefaultApp: "contextMenu.openWithDefaultApp"
        case .quickLook: "contextMenu.quickLook"
        case .openTerminalHere: "contextMenu.openTerminalHere"
        case .copy: "contextMenu.copy"
        case .paste: "contextMenu.paste"
        case .duplicate: "contextMenu.duplicate"
        case .copyPath: "contextMenu.copyPath"
        case .copyRelativePath: "contextMenu.copyRelativePath"
        case .rename: "contextMenu.rename"
        case .moveToTrash: "contextMenu.moveToTrash"
        }
    }

    /// The shortcut shown next to the title (the key itself is handled elsewhere, see `ShortcutRegistry`): Move to
    /// Trash from `keymap`, and the tree's fixed Copy, Paste and Duplicate keys.
    func shortcut(in keymap: Keymap) -> Shortcut? {
        switch self {
        case .moveToTrash: keymap.shortcut(for: .moveToTrash)
        case .copy: ShortcutRegistry.copyTreeItem
        case .paste: ShortcutRegistry.pasteTreeItem
        case .duplicate: ShortcutRegistry.duplicateTreeItem
        default: nil
        }
    }

    /// Destructive actions are drawn as such (the system red role).
    var isDestructive: Bool {
        self == .moveToTrash
    }
}
