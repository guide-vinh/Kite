import Foundation

/// The context menu of an editor tab: its items in display order (two sections separated by a divider) and which are
/// enabled. Pure.
///
/// - Close is always enabled; Close Others needs another tab; Close Tabs to the Right needs a tab after this one.
/// - Keep Open is shown only for the preview tab (a permanent tab has nothing to keep).
/// - With `paneMove` (SPLIT) a section between them holds Split Right (unsplit; needs another tab) or Move to Other
///   Pane (split).
/// - Reveal in File Tree and Copy Relative Path need the file inside the project folder (a Changes row can open a
///   file of a repository whose root is above the project); Reveal in Finder and Copy Path are always enabled.
struct EditorTabContextMenu: Equatable, Sendable {
    let tabID: UUID
    let url: URL
    /// "Copy Relative Path" text: relative to the project root, `/`-separated; `nil` outside it.
    let relativePath: String?
    /// Items in display order; a divider separates two sections.
    let sections: [[EditorTabContextMenuItem]]

    /// - Parameters:
    ///   - index: the tab's position in its pane's strip; `count` the number of tabs there.
    init(
        tabID: UUID, url: URL, isPreview: Bool, index: Int, count: Int, projectRoot: URL,
        paneMove: EditorTabPaneMove? = nil
    ) {
        self.tabID = tabID
        self.url = url
        let relativePath = ProjectRelativePath.text(of: url, root: projectRoot)
        self.relativePath = relativePath
        var closing = [
            EditorTabContextMenuItem(action: .close, isEnabled: true),
            EditorTabContextMenuItem(action: .closeOthers, isEnabled: count > 1),
            EditorTabContextMenuItem(action: .closeTabsToTheRight, isEnabled: index < count - 1),
        ]
        if isPreview {
            closing.append(EditorTabContextMenuItem(action: .keepOpen, isEnabled: true))
        }
        let file = [
            EditorTabContextMenuItem(action: .revealInFileTree, isEnabled: relativePath != nil),
            EditorTabContextMenuItem(action: .revealInFinder, isEnabled: true),
            EditorTabContextMenuItem(action: .copyPath, isEnabled: true),
            EditorTabContextMenuItem(action: .copyRelativePath, isEnabled: relativePath != nil),
        ]
        let panes = paneMove.map { move in
            [EditorTabContextMenuItem(action: move.isSplit ? .moveToOtherPane : .splitRight, isEnabled: move.isEnabled)]
        }
        sections = [closing] + (panes.map { [$0] } ?? []) + [file]
    }

    var items: [EditorTabContextMenuItem] {
        sections.flatMap(\.self)
    }

    /// Whether `action` is in the menu and enabled.
    func isEnabled(_ action: EditorTabContextAction) -> Bool {
        items.first { $0.action == action }?.isEnabled ?? false
    }
}
