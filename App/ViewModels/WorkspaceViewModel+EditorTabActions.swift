import Foundation

/// Opening files permanently or at a position, and the editor tab context menu's actions.
extension WorkspaceViewModel {
    /// A double click on a tree or Changes row: the file opens in a permanent tab (its preview tab, opened by the
    /// first click while "Use preview tab" is on, is pinned). Waits for the first click's open, so the file is not
    /// loaded twice. Folders open no tab (as a selection). Returns the task (awaited by tests).
    @discardableResult
    func openPermanently(_ url: URL) -> Task<Void, Never> {
        let pending = lastSelectTask
        return Task { [editorTabs] in
            await pending?.value
            await editorTabs.open(url, mode: .permanent)
        }
    }

    /// Opens `url` like a single click (a permanent tab, or the preview tab when that setting is on; or activates its
    /// tab), selects `length` characters at the 1-based `line` and
    /// `column` (counted in characters; clamped) and scrolls them into view. Moves the tree / Changes selection to
    /// the file like a click. Entry point for search results. Returns the task (awaited by tests).
    @discardableResult
    func open(url: URL, line: Int, column: Int, length: Int = 0) -> Task<Void, Never> {
        let selecting = select(url)
        return Task { [editorTabs] in
            await selecting.value
            await editorTabs.open(url, line: line, column: column, length: length)
        }
    }

    /// The context menu of tab `tab`.
    func editorTabMenu(for tab: EditorTab) -> EditorTabContextMenu {
        let tabs = editorTabs.tabs
        return EditorTabContextMenu(
            tabID: tab.id,
            url: tab.url,
            isPreview: tab.isPreview,
            index: tabs.firstIndex { $0.id == tab.id } ?? 0,
            count: tabs.count,
            projectRoot: project.url
        )
    }

    /// Runs `action` from `menu`; a disabled action does nothing. Returns the task (awaited by tests).
    @discardableResult
    func perform(_ action: EditorTabContextAction, from menu: EditorTabContextMenu) -> Task<Void, Never> {
        guard menu.isEnabled(action) else {
            return Task {}
        }
        let id = menu.tabID
        return Task { [editorTabs, actions] in
            switch action {
            case .close: await editorTabs.close(id)
            case .closeOthers: await editorTabs.closeOthers(id)
            case .closeTabsToTheRight: await editorTabs.closeTabsToTheRight(id)
            case .keepOpen: editorTabs.keepOpen(id)
            case .revealInFileTree: await revealInTree(menu.url)
            case .revealInFinder: actions.revealInFinder(menu.url)
            case .copyPath: actions.copyPath(of: menu.url)
            case .copyRelativePath: actions.copyRelativePath(of: menu.url)
            }
        }
    }

    /// Reveal in File Tree: shows the Files tab, expands the folders above `url` and selects its row (as after a
    /// create or rename in the tree; the list is not scrolled to the row).
    func revealInTree(_ url: URL) async {
        sidebarTab = .files
        await tree.reveal(url)
        await select(url).value
    }
}
