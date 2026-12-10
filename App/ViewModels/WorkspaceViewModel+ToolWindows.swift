/// The workspace's tool windows (`ToolWindowsViewModel`): the sidebar segment, the editor and terminal focus they
/// read, and a new terminal tab showing the terminal.
extension WorkspaceViewModel {
    /// The sidebar segment shown; setting it (a segment click, Reveal in File Tree) shows that tool window without
    /// moving focus.
    var sidebarTab: SidebarTab {
        get { toolWindows.sidebarTab }
        set { toolWindows.show(ToolWindow(sidebarTab: newValue)) }
    }

    /// View > Tool Windows and the tool windows' keys: show and focus, focus, or hide (`ToolWindowsViewModel.toggle`).
    /// Every key moves the keyboard, so like every card opener it first closes the open card (the keyboard never
    /// goes to a tool window behind a card); while git runs the card stays and the key waits until git ends
    /// (`performToolWindowFocusMove`, UX1-18).
    func toggleToolWindow(_ toolWindow: ToolWindow) {
        performToolWindowFocusMove { [weak self] in
            guard let self else { return }
            if toolWindow == .terminal, terminal.showsTerminalsAsTabs {
                focusTerminalAsTab() // No panel to show: the terminal tab (`+TerminalLayout`).
            } else {
                toolWindows.toggle(toolWindow)
            }
        }
    }

    /// View > Tool Windows > Maximize Terminal, its key, the terminal header's button and a double click on the
    /// editor / terminal divider. Maximizing moves the keyboard to the terminal, so like a tool window key it first
    /// closes the open card, and waits while git runs (`performToolWindowFocusMove`).
    func toggleTerminalMaximized() {
        performToolWindowFocusMove { [weak self] in
            self?.toolWindows.toggleTerminalMaximized()
        }
    }

    /// The terminal panel's two buttons (`ToolWindowsViewModel.setTerminalPanelShown`). They move the keyboard, so
    /// like the Terminal key they first close the open card. Nothing as editor tabs: there is no panel.
    func setTerminalPanelShown(_ isShown: Bool) {
        performToolWindowFocusMove { [weak self] in
            guard let self, !terminal.showsTerminalsAsTabs else { return }
            toolWindows.setTerminalPanelShown(isShown)
        }
    }

    /// The editor strip's maximize button while its active tab is a terminal (TERMTAB, live0110 item 6): the editor
    /// area alone, or the layout back. Like Maximize Terminal it first closes the open card.
    func toggleEditorMaximized() {
        performToolWindowFocusMove { [weak self] in
            self?.toolWindows.toggleEditorMaximized()
        }
    }

    /// Maximize Terminal's menu item and key: restores while a pane is maximized; else maximizes the container that
    /// hosts the acting terminal (`ContainerReveal.maximizeTarget`): the panel for a panel terminal, the editor area
    /// for an editor-area one and for every terminal in Tabs layout, where the panel is hidden (CROSSMODE F6: it
    /// maximized the hidden panel over an empty window). An editor-area terminal that is not the active tab (a file
    /// is) is shown first; in Tabs layout without a terminal, one opens (as the Terminal key does).
    func toggleMaximizeForActingTerminal() {
        guard !toolWindows.isMaximized else {
            toggleTerminalMaximized() // Restores whichever pane is maximized.
            return
        }
        let acting = terminal.actingTab
        let target = ContainerReveal.maximizeTarget(actingInEditorArea: acting?.isInEditorArea, layout: containerLayout)
        guard target == .editor else {
            toggleTerminalMaximized()
            return
        }
        if editorTabs.activeTab?.terminal == nil {
            if let acting, acting.isInEditorArea {
                showTerminalInEditorArea(acting.id)
            } else {
                focusTerminalAsTab()
            }
        }
        toggleEditorMaximized()
    }

    /// Wires the tool windows to the editor and the terminal (called once from `init`).
    func connectToolWindows() {
        toolWindows.isTerminalFocused = { [weak self] in
            // The Terminal tool window's own tabs only: a terminal of the editor area belongs to the editor (TERMTAB).
            self?.terminal.focusedTab.map { !$0.isInEditorArea } ?? false
        }
        toolWindows.focusEditor = { [weak self] in
            guard let editorTabs = self?.editorTabs, editorTabs.activeTab != nil else {
                return false
            }
            editorTabs.focusActiveEditor()
            return true
        }
        toolWindows.onMaximizedPaneChange = { [weak self] _ in
            self?.updateEditorAreaShown()
        }
        updateEditorAreaShown()
        commit.focusFallback = { [weak self] in
            self?.toolWindows.focusFallback() // A commit that succeeded, its field's previous owner gone (UX1-17).
        }
        terminal.onUserOpenedTab = { [weak self] in
            guard let self, !terminal.showsTerminalsAsTabs else {
                return // As editor tabs the new tab is the strip's active one, with the keyboard.
            }
            toolWindows.showAndFocus(.terminal) // ⌘T or Open Terminal Here with the panel hidden.
        }
        connectCardYield()
    }

    /// The bell's "in view" for editor-area terminals follows whether the editor area is on screen (CROSSMODE F11).
    private func updateEditorAreaShown() {
        terminal.setEditorAreaShown(ContainerReveal.isShown(.editorArea, in: containerLayout))
    }
}
