import Foundation

/// Opening files permanently or at a position, and the editor tab context menu's actions.
extension WorkspaceViewModel {
    /// A double click on a tree or Changes row: the file opens in a permanent tab (its preview tab, opened by the
    /// first click while "Use preview tab" is on, is pinned). Waits for the first click's open, so the file is not
    /// loaded twice. Folders open no tab (as a selection). Returns the task (awaited by tests).
    @discardableResult
    func openPermanently(_ url: URL) -> Task<Void, Never> {
        reveal(.editorArea) // Nothing opens behind a maximized terminal; a maximized editor area stays (F12).
        let pending = lastSelectTask
        return Task { [editorTabs] in
            await pending?.value
            await editorTabs.open(url, mode: .permanent)
        }
    }

    /// A Changes row: its diff, in the preview tab, or `pinned` with the keyboard in it. Waits for the previous open,
    /// so
    /// a double click's pin finds the tab its first click opened. Returns the task (awaited by tests).
    @discardableResult
    func openDiff(of row: GitChangeRow, repository: URL, pinned: Bool) -> Task<Void, Never> {
        reveal(.editorArea) // Nothing opens behind a maximized terminal; a maximized editor area stays (F12).
        let url = row.url(in: repository)
        let pending = lastSelectTask
        let task = Task { [editorTabs] in
            await pending?.value
            await editorTabs.openDiff(
                DiffTabKey(row: row), url: url, repository: repository, mode: pinned ? .permanent : .preview
            )
            if pinned {
                editorTabs.focusActiveEditor()
            }
        }
        lastSelectTask = task
        return task
    }

    /// Opens `url` like a single click (a permanent tab, or the preview tab when that setting is on; or activates its
    /// tab), selects `length` characters at the 1-based `line` and
    /// `column` (counted in characters; clamped) and scrolls them into view. Moves the tree / Changes selection to
    /// the file like a click. Entry point for search results. If a newer selection (a tree or Changes click, another
    /// result, a tab activation) happened while the file was opening, the position is dropped: nothing more is
    /// opened or selected, so the newer selection keeps the main area. Returns the task (awaited by tests).
    @discardableResult
    func open(url: URL, line: Int, column: Int, length: Int = 0) -> Task<Void, Never> {
        let selecting = select(url)
        return Task { [weak self] in
            await selecting.value
            guard let self, isLatestSelection(selecting, of: url) else {
                return
            }
            await editorTabs.open(url, line: line, column: column, length: length)
        }
    }

    /// Whether `task` (a `select(url)`) is still the latest selection: no later `select(_:)` and no tab of another
    /// file activated since.
    private func isLatestSelection(_ task: Task<Void, Never>, of url: URL) -> Bool {
        lastSelectTask == task && selection?.standardizedFileURL == url.standardizedFileURL
    }

    /// The context menu of tab `tab` (Close Others / to the Right count within its pane, SPLIT).
    func editorTabMenu(for tab: EditorTab) -> EditorTabContextMenu {
        let tabs = editorTabs.tabs(in: editorTabs.panes.pane(of: tab.id))
        return EditorTabContextMenu(
            tabID: tab.id,
            url: tab.url,
            isPreview: tab.isPreview,
            index: tabs.firstIndex { $0.id == tab.id } ?? 0,
            count: tabs.count,
            projectRoot: project.url,
            paneMove: editorTabPaneMove(for: tab.id)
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
            case .splitRight, .moveToOtherPane: await moveEditorTabToOtherPane(id)?.value
            case .revealInFileTree: await revealInTree(menu.url)
            case .revealInFinder: actions.revealInFinder(menu.url)
            case .copyPath: actions.copyPath(of: menu.url)
            case .copyRelativePath: actions.copyRelativePath(of: menu.url)
            }
        }
    }

    /// Reveal in File Tree: shows the Files tab, expands the folders above `url`, selects its row and scrolls it into
    /// view (as after a create or rename in the tree).
    func revealInTree(_ url: URL) async {
        sidebarTab = .files
        await tree.reveal(url)
        await select(url).value
    }
}
