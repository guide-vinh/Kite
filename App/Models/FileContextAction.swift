import SwiftUI

/// One command of the file tree / Changes context menu.
enum FileContextAction: CaseIterable, Sendable, Hashable {
    case newFile
    case newFolder
    case revealInFinder
    case openWithDefaultApp
    case openTerminalHere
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
        case .openTerminalHere: "contextMenu.openTerminalHere"
        case .copyPath: "contextMenu.copyPath"
        case .copyRelativePath: "contextMenu.copyRelativePath"
        case .rename: "contextMenu.rename"
        case .moveToTrash: "contextMenu.moveToTrash"
        }
    }

    /// The shortcut shown next to the title (the key itself is handled elsewhere, see `ShortcutRegistry`).
    var shortcutAction: ShortcutAction? {
        self == .moveToTrash ? .moveToTrash : nil
    }

    /// Destructive actions are drawn as such (the system red role).
    var isDestructive: Bool {
        self == .moveToTrash
    }
}
