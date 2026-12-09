import Foundation

/// The project's terminal layout (`TerminalLayoutMode`, ADR 2026-12-04 terminal-layout-mode): ⌃⌘T, the panel header's
/// "Show Terminals as Tabs" button and the editor strip's "Show Terminals in Panel" button switch it and move every
/// terminal with it, in order; the terminal the user was in stays the shown one and keeps the keyboard. While shown as
/// tabs the panel is hidden (`WorkspaceView`) and every new terminal opens in the editor strip
/// (`TerminalTabsViewModel+LayoutMode`).
extension WorkspaceViewModel {
    /// ⌃⌘T, the strips' buttons, the tabs' context menus: the other mode.
    @discardableResult
    func toggleTerminalLayoutMode() -> Task<Void, Never> {
        terminal.showsTerminalsAsTabs ? showTerminalsInPanel() : showTerminalsAsTabs()
    }

    /// Every panel terminal to the end of the editor strip, in the panel's order; the panel's selected one (else the
    /// editor area's active terminal, else the first moved) becomes the active tab with the keyboard. Returns the task
    /// (tests await it).
    @discardableResult
    func showTerminalsAsTabs() -> Task<Void, Never> {
        let moving = terminal.panelTabs
        let shownID = terminal.selectedTabID ?? terminal.editorAreaActiveTabID ?? moving.first?.id
        terminal.setLayoutMode(.tabs)
        toolWindows.revealEditorArea()
        for tab in moving {
            terminal.moveToEditorArea(id: tab.id)
        }
        terminal.focusClaimTabID = shownID
        return Task { [editorTabs, terminal] in
            for tab in moving {
                await editorTabs.insertTerminal(tab, activate: false)
            }
            terminal.setEditorAreaOrder(editorTabs.terminalOrder)
            if let shownID, let stripTab = editorTabs.tab(forTerminal: shownID) {
                await editorTabs.selectFromStrip(stripTab.id)
            }
        }
    }

    /// Every editor-area terminal back to the end of the panel's strip, in the editor strip's order; the panel is shown
    /// with the editor area's active terminal (else the panel's selection, else the last moved) selected and focused.
    /// Returns the task (tests await it).
    @discardableResult
    func showTerminalsInPanel() -> Task<Void, Never> {
        let order = editorTabs.terminalOrder
        let shownID = terminal.editorAreaActiveTabID ?? terminal.selectedTabID ?? order.last
        terminal.setLayoutMode(.split)
        for id in order {
            terminal.moveToPanel(id: id)
        }
        if let shownID {
            terminal.select(id: shownID)
        }
        terminal.focusClaimTabID = shownID
        toolWindows.showAndFocus(.terminal)
        return Task { [editorTabs] in
            for id in order {
                await editorTabs.removeTerminal(id)
            }
        }
    }

    /// The Terminal tool window's key and "focus the terminal" while the terminals are editor tabs: the editor area's
    /// active terminal (else the last one in the strip) is shown with the keyboard; with none, a new one opens there.
    func focusTerminalAsTab() {
        let id = terminal.editorAreaActiveTabID ?? editorTabs.terminalOrder.last
        guard let id else {
            terminal.newTab()
            return
        }
        showTerminalInEditorArea(id)
    }
}
