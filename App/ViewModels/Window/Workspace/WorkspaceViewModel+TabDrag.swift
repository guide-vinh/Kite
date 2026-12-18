import Foundation

/// Dragging tabs between and within the strips (DRAGTABS, ADR 2026-12-03-terminal-tabs-drag-between-strips). A drop
/// between the strips takes the same path as ⌃⌘T (`moveTerminalToEditorArea` / `moveTerminalToPanel`), at the slot it
/// was let go, so the session, its process, view, scrollback, title, badges and Chat go with the tab; a drop in the
/// same strip only reorders it. A file or diff tab moves only within the editor strip. Both strips' orders are written
/// for the restore.
extension WorkspaceViewModel {
    /// A drag of `item` started from a chip of `strip` (`nil`: no chip, tests) by the press `press` (the mouse-down's
    /// timestamp; `nil`: no press, tests). Returns whether the drag began; the chip starts its drag session only then.
    /// A chip whose tab is no longer in its strip begins nothing, and one press begins one drag (DROPFOCUS: two chips'
    /// monitors took the same press, the second begin replaced the dragged tab while AppKit kept the first session,
    /// so the drop's payload named another tab and nothing moved).
    @discardableResult
    func beginTabDrag(
        _ item: TabStripDragState.Item, from strip: TabStripDragState.Strip? = nil, press: TimeInterval? = nil
    ) -> Bool {
        if let strip, !isTab(item, in: strip) {
            services.logger.info("Tab drag: the chip's tab is no longer in its strip; not begun")
            return false
        }
        let isTerminal = switch item {
        case .panelTerminal: true
        case let .editorTab(id): editorTabs.tab(withID: id)?.terminal != nil
        }
        return tabDrag.begin(item, isTerminal: isTerminal, press: press)
    }

    /// Whether `item` is a tab of `strip` now (a chip's view outlived its tab's move: it never begins a drag).
    private func isTab(_ item: TabStripDragState.Item, in strip: TabStripDragState.Strip) -> Bool {
        switch (item, strip.editorPane) {
        case let (.panelTerminal(id), nil):
            terminal.panelTabs.contains { $0.id == id }
        case let (.editorTab(id), pane?):
            editorTabs.tab(withID: id) != nil && editorTabs.panes.pane(of: id) == pane
        case (.panelTerminal, _?), (.editorTab, nil):
            false
        }
    }

    /// Drops `item` (the tab dragged when the drop happened) into `slot` of `strip` when `payload` names it; nothing
    /// for a foreign drop or a file or diff tab over the panel. Ends the drag. Returns the move's task (tests await
    /// it); `nil` when nothing moves asynchronously.
    @discardableResult
    func dropDraggedTab(
        _ item: TabStripDragState.Item?, on strip: TabStripDragState.Strip, atSlot slot: Int, payload: String?
    ) -> Task<Void, Never>? {
        tabDrag.end()
        guard let item = TabStripDragState.dropped(item, payload: payload) else {
            services.logger.info("Tab drag: dropped item is not the dragged tab; ignored")
            return nil
        }
        return drop(item, on: strip, atSlot: slot)
    }

    /// Moves `item` into `slot` of `strip` (`dropDraggedTab`, and tests without a drag).
    @discardableResult
    func drop(_ item: TabStripDragState.Item, on strip: TabStripDragState.Strip, atSlot slot: Int)
        -> Task<Void, Never>?
    {
        switch (item, strip.editorPane) {
        case let (.panelTerminal(id), nil):
            terminal.movePanelTab(id: id, toSlot: slot)
            return nil
        case let (.panelTerminal(id), pane?):
            return moveTerminalToEditorArea(id, atSlot: slot, pane: pane)
        case let (.editorTab(id), pane?):
            return moveEditorTab(id, to: pane, atSlot: slot)
        case let (.editorTab(id), nil):
            guard let terminalID = editorTabs.tab(withID: id)?.terminal?.id else {
                return nil // A file or diff tab never goes into the terminal panel.
            }
            return moveTerminalToPanel(terminalID, atSlot: slot)
        }
    }

    /// Editor tab `id` dropped into `slot` of `pane`'s strip: a reorder in its own pane (at once), else a move to the
    /// other pane (SPLIT, `EditorTabsViewModel+Panes`). The terminals' strip order is written for the restore.
    private func moveEditorTab(_ id: UUID, to pane: EditorPane, atSlot slot: Int) -> Task<Void, Never>? {
        guard editorTabs.panes.pane(of: id) != pane else {
            if editorTabs.reorder(id, inPaneToSlot: slot) {
                terminal.setEditorAreaOrder(editorTabs.terminalOrder)
            }
            return nil
        }
        claimKeyboardForPaneMove(id)
        return Task { [editorTabs, terminal] in
            await editorTabs.move(id, to: pane, atSlot: slot)
            terminal.setEditorAreaOrder(editorTabs.terminalOrder)
        }
    }
}
