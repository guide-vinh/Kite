/// The keyboard across an in-window project switch (UX1-02). A window keeps the views of every project it showed
/// (UX1-01), so a switch only hides one and shows the other: the window calls `projectWillHide()` on the project it
/// leaves (and takes the keyboard from its invisible views) and `projectDidShow()` on the one it shows. The part that
/// had the keyboard there (`WorkspaceFocusOwner`: the editor, Files, Changes, the commit field or the terminal) gets it
/// back; when it is gone (its tab closed, its tool window hidden) or nothing had it, `ToolWindowsViewModel
/// .focusFallback()` decides. A hidden project's terminal never takes the keyboard on its own, and a shown one only
/// once the restore is over (`focusMemory.blocksTerminalSelfFocus`).
extension WorkspaceViewModel {
    /// Feeds the focus memory from the views' focus reports (called once from `init`).
    func connectFocusMemory() {
        focusMemory.current = { [weak self] in
            guard let self else { return nil }
            return WorkspaceFocusOwner.current(
                commitField: commit.isFieldFocused,
                editor: editorTabs.isEditorFocused
                    || editorTabs.isTerminalFocused(focusedTerminalID: terminal.focusedTabID), // TERMTAB.
                toolWindow: toolWindows.focusedToolWindow
            )
        }
    }

    /// Another project of the window is being shown: the keyboard's owner here is kept. Returns whether a part of this
    /// project has the keyboard now, which the window must take away.
    @discardableResult
    func projectWillHide() -> Bool {
        focusMemory.hide()
    }

    /// This project is shown again: asks its kept owner (or the fallback) to take the keyboard. Nothing the first time
    /// the project is shown: its terminal takes the keyboard as its first tab appears. Nothing either while a card of
    /// the project is still open (⌥⌘N does not close it): its field takes the keyboard back as it is shown
    /// (`FocusOnAppearTextField`, Find in Files' query `FindPopupNativeField`; review C M1 covers every card
    /// `hasOpenCard` counts), and the card gives it to the owner when it closes (review A M1).
    func projectDidShow() {
        let shown = focusMemory.show()
        guard shown.wasHidden, !hasOpenCard else { return }
        let restore = WorkspaceFocusOwner.restore(
            for: shown.owner, hasEditorTab: editorTabs.activeTab != nil, isVisible: toolWindows.isVisible
        )
        switch restore {
        case .editor:
            editorTabs.focusActiveEditor()
        case let .toolWindow(toolWindow):
            toolWindows.requestFocus(toolWindow)
        case .commitField:
            commit.requestFocus()
        case .fallback:
            guard toolWindows.focusFallback() != nil else { return } // Nothing shown can take the keyboard.
        }
        focusMemory.beginRestore(restore)
    }
}
