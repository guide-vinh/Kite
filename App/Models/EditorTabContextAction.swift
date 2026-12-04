import SwiftUI

/// One command of an editor tab's context menu.
enum EditorTabContextAction: CaseIterable, Sendable, Hashable {
    case close
    case closeOthers
    case closeTabsToTheRight
    case keepOpen
    /// SPLIT: the tab opens the other pane (unsplit) …
    case splitRight
    /// … or goes to it (split).
    case moveToOtherPane
    case revealInFileTree
    case revealInFinder
    case copyPath
    case copyRelativePath

    /// The menu title. Reveal in Finder and the two Copy items reuse the file context menu's titles (`Workspace`).
    var title: LocalizedStringKey {
        switch self {
        case .close: "editor.tab.menu.close"
        case .closeOthers: "editor.tab.menu.closeOthers"
        case .closeTabsToTheRight: "editor.tab.menu.closeToTheRight"
        case .keepOpen: "editor.tab.menu.keepOpen"
        case .splitRight: "editor.tab.menu.splitRight"
        case .moveToOtherPane: "editor.tab.menu.moveToOtherPane"
        case .revealInFileTree: "editor.tab.menu.revealInFileTree"
        case .revealInFinder: "contextMenu.revealInFinder"
        case .copyPath: "contextMenu.copyPath"
        case .copyRelativePath: "contextMenu.copyRelativePath"
        }
    }

    /// The string table holding `title`.
    var tableName: String {
        switch self {
        case .revealInFinder, .copyPath, .copyRelativePath: "Workspace"
        case .close, .closeOthers, .closeTabsToTheRight, .keepOpen, .revealInFileTree, .splitRight, .moveToOtherPane:
            "Editor"
        }
    }
}
