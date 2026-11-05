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
    func toggleToolWindow(_ toolWindow: ToolWindow) {
        toolWindows.toggle(toolWindow)
    }

    /// Wires the tool windows to the editor and the terminal (called once from `init`).
    func connectToolWindows() {
        toolWindows.isTerminalFocused = { [weak self] in
            self?.terminal.isTerminalFocused ?? false
        }
        toolWindows.focusEditor = { [weak self] in
            guard let editorTabs = self?.editorTabs, editorTabs.activeTab != nil else {
                return false
            }
            editorTabs.focusActiveEditor()
            return true
        }
        terminal.onUserOpenedTab = { [weak self] in
            self?.toolWindows.showAndFocus(.terminal) // ⌘T or Open Terminal Here with the panel hidden.
        }
    }
}
