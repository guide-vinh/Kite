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
            self?.toolWindows.toggle(toolWindow)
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
        commit.focusFallback = { [weak self] in
            self?.toolWindows.focusFallback() // A commit that succeeded, its field's previous owner gone (UX1-17).
        }
        terminal.onUserOpenedTab = { [weak self] in
            self?.toolWindows.showAndFocus(.terminal) // ⌘T or Open Terminal Here with the panel hidden.
        }
        connectCardYield()
    }
}
