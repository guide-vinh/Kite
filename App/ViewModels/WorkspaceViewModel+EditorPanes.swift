import Foundation

/// The editor area's two panes from the menus, the keys and drags (SPLIT, ADR 2026-12-04 editor-split-panes): ⌘\ and
/// the tab menu send a tab to the other pane, ⌃⌘← / ⌃⌘→ give a pane the keyboard, and a tab dropped on an edge of the
/// editor area opens that side. A terminal pill from the panel moves into the editor area first (the ⌃⌘T path, its
/// session kept). After every move the terminals' strip order is written for the restore.
extension WorkspaceViewModel {
    /// Whether ⌘\ can act: the active editor tab can go to the other pane (`EditorTabsViewModel.canMoveToOtherPane`).
    var canSplitActiveEditorTab: Bool {
        editorTabs.activeTabID.map(editorTabs.canMoveToOtherPane) ?? false
    }

    /// ⌘\ (Window > Split Right / Move Tab to Other Pane): the active editor tab goes to the other pane. Returns the
    /// task (tests await it); `nil` when it cannot move.
    @discardableResult
    func splitActiveEditorTab() -> Task<Void, Never>? {
        guard let id = editorTabs.activeTabID else {
            return nil
        }
        return moveEditorTabToOtherPane(id)
    }

    /// The tab menu's Split Right / Move to Other Pane: tab `id` goes to the other pane, shown there with the keyboard.
    /// The editor area is brought on screen first (a maximized terminal panel restores the layout).
    @discardableResult
    func moveEditorTabToOtherPane(_ id: UUID) -> Task<Void, Never>? {
        guard editorTabs.canMoveToOtherPane(id) else {
            return nil
        }
        toolWindows.revealEditorArea()
        claimKeyboardForPaneMove(id)
        return Task { [editorTabs, terminal] in
            await editorTabs.moveToOtherPane(id)
            terminal.setEditorAreaOrder(editorTabs.terminalOrder)
        }
    }

    /// The tab menu's pane item for tab `id`: Split Right while unsplit, Move to Other Pane while split.
    func editorTabPaneMove(for id: UUID) -> EditorTabPaneMove {
        EditorTabPaneMove(isSplit: editorTabs.isSplit, isEnabled: editorTabs.canMoveToOtherPane(id))
    }

    /// ⌃⌘← / ⌃⌘→: `pane` (the left / right one) takes the keyboard. Returns the task; `nil` when unsplit or `pane` has
    /// it already.
    @discardableResult
    func focusEditorPane(_ pane: EditorPane) -> Task<Void, Never>? {
        guard editorTabs.canFocus(pane) else {
            return nil
        }
        toolWindows.revealEditorArea()
        return Task { [editorTabs] in
            await editorTabs.focus(pane)
        }
    }

    /// Whether the dragged `item` can split the editor area at an edge (its edge zones highlight): an editor tab that
    /// is not alone, or a panel terminal while the editor area has a tab (it joins them, then splits).
    func canDropAtEditorEdge(_ item: TabStripDragState.Item) -> Bool {
        switch item {
        case let .editorTab(id): editorTabs.canMoveToOtherPane(id)
        case .panelTerminal: !editorTabs.tabs.isEmpty
        }
    }

    /// The dragged `item` let go on the editor area's `pane` edge when `payload` names it (a foreign drop does
    /// nothing). Ends the drag. Returns the task (tests await it).
    @discardableResult
    func dropDraggedTab(_ item: TabStripDragState.Item?, atEdge pane: EditorPane, payload: String?)
        -> Task<Void, Never>?
    {
        tabDrag.end()
        guard let item = TabStripDragState.dropped(item, payload: payload), canDropAtEditorEdge(item) else {
            services.logger.info("Tab drag: edge drop of no draggable tab; ignored")
            return nil
        }
        return drop(item, atEdge: pane)
    }

    /// Moves `item` to the editor area's `pane` edge (`dropDraggedTab(_:atEdge:payload:)`, and tests without a drag).
    @discardableResult
    func drop(_ item: TabStripDragState.Item, atEdge pane: EditorPane) -> Task<Void, Never>? {
        if case let .editorTab(id) = item {
            claimKeyboardForPaneMove(id)
        }
        let entering: Task<Void, Never>? = switch item {
        case .editorTab: nil
        case let .panelTerminal(id): moveTerminalToEditorArea(id) // Into the editor area first, then to its side.
        }
        return Task { [editorTabs, terminal] in
            await entering?.value
            let stripID: UUID? = switch item {
            case let .editorTab(id): id
            case let .panelTerminal(id): editorTabs.tab(forTerminal: id)?.id
            }
            guard let stripID else {
                return
            }
            await editorTabs.dropAtEdge(stripID, pane: pane)
            terminal.setEditorAreaOrder(editorTabs.terminalOrder)
        }
    }

    /// Editor tab `id` is moving to the other pane with the keyboard: when it is a terminal, it claims the keyboard
    /// (`TerminalTabsViewModel.focusClaimTabID`), so the terminal its old pane shows next does not take it as it is
    /// shown; that terminal's late focus report gave the old pane the focus while the keys stayed in the moved one,
    /// and the next ⌘T, New AI Session or Run task opened there (CROSSMODE F10).
    func claimKeyboardForPaneMove(_ id: UUID) {
        if let terminalID = editorTabs.tab(withID: id)?.terminal?.id {
            terminal.focusClaimTabID = terminalID
        }
    }
}
