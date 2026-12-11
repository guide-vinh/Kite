import Foundation

/// Reopen Closed Tab (REOPENTAB, ADR 2026-12-11-reopen-closed-tab): the last tab the user closed in this project, a
/// file or a terminal, comes back; again goes further back (`closedTabs`, at most `Limits.maxClosedTabs`, in memory
/// only). File > Reopen Closed Tab and the context menus of both tab strips call `reopenClosedTab()`.
extension WorkspaceViewModel {
    /// Collects the tabs the editor strip and the terminal panel close (called once from `init`). A terminal shown in
    /// the editor area keeps its place there (pane and position), read while its strip tab is still in place.
    func connectReopenClosedTab() {
        editorTabs.onClosedForReopen = { [weak closedTabs] entry in
            closedTabs?.push(entry)
        }
        terminal.onClosedForReopen = { [weak closedTabs, weak editorTabs] closed, id in
            var closed = closed
            closed.editorPlace = editorTabs?.place(ofTerminal: id)
            closedTabs?.push(.terminal(closed))
        }
    }

    /// Brings back the newest closed tab, with the keyboard in it; nothing when there is none. Returns the task
    /// (awaited by tests; an editor-area terminal joins the strip in a task of its own, `addReopenedToEditorStrip`).
    @discardableResult
    func reopenClosedTab() -> Task<Void, Never> {
        guard let entry = closedTabs.pop() else {
            return Task {}
        }
        switch entry {
        case let .editor(closed):
            reveal(.editorArea)
            return Task { [editorTabs] in
                await editorTabs.reopen(closed)
            }
        case let .terminal(closed):
            return Task { [weak self] in
                guard let tab = await self?.terminal.reopen(closed), !tab.isInEditorArea else {
                    return
                }
                self?.focusTerminal(tab.id) // The Terminal tool window shown, the tab selected with the keyboard.
            }
        }
    }

    /// A reopened terminal of the editor area: back at `place` (in its pane while that exists), else after the active
    /// tab; the active tab, with the keyboard.
    func addReopenedToEditorStrip(_ tabs: [TerminalTab], at place: EditorStripPlace?) {
        toolWindows.revealEditorArea()
        Task { [editorTabs, terminal] in
            for tab in tabs {
                let pane = place.map { editorTabs.existingPane($0.pane) }
                await editorTabs.insertTerminal(tab, activate: true, atSlot: place?.slot, pane: pane)
            }
            terminal.setEditorAreaOrder(editorTabs.terminalOrder)
        }
    }
}
