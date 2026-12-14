import Foundation

/// Terminals in the editor area (TERMTAB, ADR 2026-12-03): the workspace keeps the terminal panel's placement
/// (`TerminalTabsViewModel+Placement`) and the editor strip (`EditorTabsViewModel+Terminals`) in step. A move changes
/// only where the tab is shown: the session, its process and its view stay (the view changes container).
extension WorkspaceViewModel {
    /// Wires the terminal panel and the editor strip together (called once from `init`, after `connectChat()`, whose
    /// tab-closed callback runs first).
    func connectTerminalTabs() {
        terminal.onEditorAreaTabsAdded = { [weak self] tabs, entry in
            self?.addToEditorStrip(tabs, entry: entry)
        }
        terminal.onFirstTabsSettledOutsideEditorArea = { [weak toolWindows] in
            toolWindows?.applyRememberedEditorMaximize(hasTerminalTab: false) // Nothing to show maximized.
        }
        terminal.onMoveRequest = { [weak self] _ in
            self?.toggleTerminalLayoutMode() // Every terminal moves (`+TerminalLayout`).
        }
        terminal.onRevealEditorAreaTab = { [weak self] id in
            self?.showTerminalInEditorArea(id)
        }
        let closed = terminal.onTabClosed
        terminal.onTabClosed = { [weak editorTabs, weak terminal] id in
            closed?(id)
            // The workspace closing ends every tab (`terminateAll`): the strip keeps them, so it is not written without
            // its terminals (a pane left empty would un-split it, and Close Project then reopen lost the split).
            guard terminal?.isClosed != true else {
                return
            }
            Task { await editorTabs?.removeTerminal(id) }
        }
        editorTabs.onTerminalFocusRequest = { [weak terminal] id in
            terminal?.claimFocus(tabID: id)
        }
        connectEditorStripTerminals()
    }

    /// The editor strip's side of `connectTerminalTabs()`: where an editor-area terminal sits, and the strip's active
    /// tab, other pane and close requests reported to the terminal panel.
    private func connectEditorStripTerminals() {
        terminal.editorStripIndex = { [weak editorTabs] id in
            editorTabs?.tabs.firstIndex { $0.terminal?.id == id }
        }
        editorTabs.onActiveTabChange = { [weak terminal] tab in
            terminal?.editorAreaActivated(tab?.terminal?.id)
        }
        editorTabs.onOtherPaneTabChange = { [weak terminal] tab in
            terminal?.editorAreaOtherPaneShown(tab?.terminal?.id)
        }
        terminal.editorStripPane = { [weak editorTabs] id in
            editorTabs?.tab(forTerminal: id).map { editorTabs?.panes.pane(of: $0.id) ?? .primary } ?? .primary
        }
        editorTabs.onCloseTerminal = { [weak terminal] id in
            guard let terminal else { return false }
            await terminal.requestCloseTab(id: id).value
            return !terminal.tabs.contains { $0.id == id }
        }
    }

    /// Moves one panel terminal up (a drop into the editor strip at `slot`, DRAGTABS; the layout switch): the panel tab
    /// becomes the editor strip's active tab, with the keyboard; after the active tab, or at `slot` when given. A
    /// maximized terminal restores the layout first, so the editor area is on screen. `pane`: the pane whose strip
    /// `slot` counts in (SPLIT); `nil` counts in the whole strip. Returns the task (tests await it); `nil` when `id` is
    /// not a panel tab.
    @discardableResult
    func moveTerminalToEditorArea(
        _ id: UUID, atSlot slot: Int? = nil, pane: EditorPane? = nil
    ) -> Task<Void, Never>? {
        guard let tab = terminal.moveToEditorArea(id: id) else {
            return nil
        }
        toolWindows.revealEditorArea()
        return Task { [editorTabs, terminal] in
            await editorTabs.insertTerminal(tab, activate: true, atSlot: slot, pane: pane)
            terminal.setEditorAreaOrder(editorTabs.terminalOrder) // The restore brings them back in strip order.
        }
    }

    /// Moves one terminal back (a drop into the panel's strip at `slot`, DRAGTABS; the layout switch): the tab
    /// goes back to the panel's strip, at its end or at `slot`, selected there with the keyboard; the Terminal tool
    /// window is shown. Returns the task (tests await it); `nil` when `id` is not in the editor area.
    @discardableResult
    func moveTerminalToPanel(_ id: UUID, atSlot slot: Int? = nil) -> Task<Void, Never>? {
        guard terminal.moveToPanel(id: id, atSlot: slot) != nil else {
            return nil
        }
        terminal.setLayoutMode(.split) // A terminal in the panel: the panel shows (ADR 2026-12-04).
        toolWindows.show(.terminal)
        return Task { [editorTabs] in
            await editorTabs.removeTerminal(id)
        }
    }

    /// One tab to the editor area, or back to the panel when it is there (⌃⌘T now switches every terminal,
    /// `+TerminalLayout`; tests move one tab with it).
    @discardableResult
    func toggleTerminalPlacement(_ id: UUID) -> Task<Void, Never>? {
        guard let tab = terminal.tabs.first(where: { $0.id == id }) else {
            return nil
        }
        return tab.isInEditorArea ? moveTerminalToPanel(id) : moveTerminalToEditorArea(id)
    }

    /// File → New Terminal in Editor Area.
    func newTerminalInEditorArea() {
        toolWindows.revealEditorArea()
        terminal.newTabInEditorArea()
    }

    /// A notification, the Run tool window or a rename asked for an editor-area terminal: its tab is activated.
    func showTerminalInEditorArea(_ id: UUID) {
        guard let tab = editorTabs.tab(forTerminal: id) else {
            return
        }
        toolWindows.revealEditorArea()
        Task { [editorTabs] in
            await editorTabs.selectFromStrip(tab.id)
        }
    }

    /// Selects terminal `id` and gives it the keyboard: an editor-area tab is activated in the editor area
    /// (`showTerminalInEditorArea(_:)`), a panel tab is selected with the Terminal tool window shown and focused.
    func focusTerminal(_ id: UUID) {
        guard let tab = terminal.tabs.first(where: { $0.id == id }) else {
            return
        }
        guard tab.isInEditorArea else {
            terminal.select(id: id)
            toolWindows.showAndFocus(.terminal)
            return
        }
        showTerminalInEditorArea(id) // Its strip tab is activated with the keyboard.
    }

    /// Gives the keyboard to the acting terminal (`TerminalTabsViewModel.actingTab`): an editor-area one in the editor
    /// area (the layout restored, so it is on screen), else the panel's selected tab (the Terminal tool window shown).
    func focusActingTerminal() {
        guard let tab = terminal.actingTab, tab.isInEditorArea else {
            if terminal.showsTerminalsAsTabs {
                focusTerminalAsTab()
            } else {
                toolWindows.showAndFocus(.terminal)
            }
            return
        }
        toolWindows.revealEditorArea()
        editorTabs.requestTerminalFocus()
    }

    // MARK: Private

    /// Adds `tabs` to the editor strip in order. Both kinds wait for the editor's own restore first, which restores
    /// nothing into a strip that already has tabs (CROSSMODE F14: the startup's first tab in Tabs layout dropped the
    /// remembered files). Opened ones: the last becomes active with the keyboard. Restored ones follow the remembered
    /// files, and the remembered active terminal is shown (else the first one when no tab is active), so a terminal
    /// chip never sits over "No file open" (LIVE018); the keyboard stays where it is.
    private func addToEditorStrip(_ tabs: [TerminalTab], entry: EditorAreaTerminalEntry) {
        if case let .reopened(place) = entry {
            addReopenedToEditorStrip(tabs, at: place)
            return
        }
        guard case let .restored(activeID, stripIndexes, secondaryPane, otherPaneShown) = entry else {
            toolWindows.revealEditorArea()
            Task { [editorTabs, terminal] in
                await editorTabs.restore() // At once after the first run: it restores once per workspace.
                for tab in tabs {
                    await editorTabs.insertTerminal(tab, activate: tab === tabs.last)
                }
                terminal.setEditorAreaOrder(editorTabs.terminalOrder)
            }
            return
        }
        Task { [editorTabs, terminal, toolWindows] in
            await editorTabs.restore()
            // DRAGTABS: each back at its place among the files, in rising order, so every earlier place stays true.
            for tab in Self.restoreOrder(tabs, stripIndexes: stripIndexes) {
                await editorTabs.insertTerminal(tab, activate: false, atSlot: stripIndexes[tab.id])
            }
            editorTabs.restorePanes( // SPLIT: back in their panes, the other pane's shown one shown again.
                ofTerminals: tabs, secondary: secondaryPane, otherPaneShown: otherPaneShown
            )
            terminal.persistTabs() // A write before they were in the strip remembered them in the primary pane.
            let remembered = activeID.flatMap { id in tabs.first { $0.id == id } }
            let shown = remembered ?? (editorTabs.activeTab == nil ? tabs.first : nil)
            if let shown, let stripTab = editorTabs.tab(forTerminal: shown.id) {
                await editorTabs.activate(stripTab.id)
            }
            toolWindows.applyRememberedEditorMaximize(hasTerminalTab: !editorTabs.terminalOrder.isEmpty)
        }
    }

    /// The restored terminals in the order they go into the strip: those with a remembered place by rising place
    /// (equal places, and those without one, keep their order), then those without.
    static func restoreOrder(_ tabs: [TerminalTab], stripIndexes: [UUID: Int]) -> [TerminalTab] {
        tabs.enumerated()
            .sorted { lhs, rhs in
                let left = stripIndexes[lhs.element.id] ?? Int.max
                let right = stripIndexes[rhs.element.id] ?? Int.max
                return left == right ? lhs.offset < rhs.offset : left < right
            }
            .map(\.element)
    }
}
