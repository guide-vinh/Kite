/// The keyboard at launch in Split layout (SPLITKEY, ADR 2026-12-14-split-keyboard-after-relaunch): the terminal
/// record says whether an editor tab had the keyboard at quit (the focus memory's last owner); when the remembered
/// terminals come back and it did, the panel's terminal is held back (`TerminalTabsViewModel+LaunchKeyboard`) and the
/// editor's active tab takes the keyboard once the remembered editor tabs are back.
extension WorkspaceViewModel {
    /// Wires the terminal's launch keyboard rule to the focus memory and the editor (called once from `init`).
    func connectLaunchKeyboard() {
        terminal.launchKeyboard.editorHasKeyboard = { [weak self] in
            self?.focusMemory.owner == .editor
        }
        terminal.launchKeyboard.onEditorKeepsKeyboard = { [weak self] in
            Task { [weak self] in
                await self?.giveLaunchKeyboardToEditor()
            }
        }
    }

    /// Waits for the remembered editor tabs, then asks the active one to take the keyboard. Nothing while a card is
    /// open (it keeps the keyboard) or the project is hidden. Without an active tab (its file is gone) the held
    /// terminal is let go and the fallback decides, so the keyboard does not stay nowhere.
    func giveLaunchKeyboardToEditor() async {
        await editorTabs.restore()
        guard focusMemory.isShown, !hasOpenCard else {
            return
        }
        guard editorTabs.activeTab != nil else {
            terminal.launchKeyboard.heldTabID = nil
            toolWindows.focusFallback()
            return
        }
        editorTabs.focusActiveEditor()
    }
}
