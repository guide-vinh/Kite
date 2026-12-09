/// The focus handle the sidebar tool windows' views use, and the one place the keyboard falls back to (UX1-03).
extension ToolWindowsViewModel {
    func focus(for toolWindow: ToolWindow) -> ToolWindowFocus {
        ToolWindowFocus(
            request: focusRequest(for: toolWindow),
            take: { [weak self] in self?.takeFocusRequest(for: toolWindow) ?? false },
            report: { [weak self] isFocused in self?.updateFocus(toolWindow, isFocused: isFocused) },
            escape: { [weak self] in self?.returnFocusToEditor() ?? false }
        )
    }

    /// Gives the keyboard to the first of these that can take it, and returns which one was asked:
    /// 1. the editor, when it has a tab (`focusEditor`);
    /// 2. the terminal, when its panel is shown;
    /// 3. the sidebar's shown tool window (Files or Changes).
    ///
    /// `nil` when none of them is there (no editor tab and nothing shown): the window keeps the keyboard.
    ///
    /// Use it whenever the keyboard leaves a view without a named new owner, so that it never ends up with nobody: the
    /// key that hides the focused tool window (`toggle(_:)`), Esc in Files or Changes (`returnFocusToEditor()`),
    /// Maximize Terminal restoring a layout whose focus owner is gone, a commit that succeeded with nothing to give the
    /// keyboard back to, a project switch whose recorded focus owner is gone. Call it **after** hiding what had the
    /// keyboard, so that a hidden tool window is never chosen. Each move is a request (`requestFocus(_:)`, the
    /// editor's own request): the view takes the keyboard on its next update, also when it only appears then.
    @discardableResult
    func focusFallback() -> FocusFallbackTarget? {
        if focusEditor() {
            return .editor
        }
        if isTerminalVisible {
            requestFocus(.terminal)
            return .toolWindow(.terminal)
        }
        guard isSidebarVisible else {
            return nil
        }
        let shown = ToolWindow(sidebarTab: sidebarTab)
        requestFocus(shown)
        return .toolWindow(shown)
    }
}
