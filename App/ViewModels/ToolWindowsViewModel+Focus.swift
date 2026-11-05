/// The focus handle the sidebar tool windows' views use.
extension ToolWindowsViewModel {
    func focus(for toolWindow: ToolWindow) -> ToolWindowFocus {
        ToolWindowFocus(
            request: focusRequest(for: toolWindow),
            take: { [weak self] in self?.takeFocusRequest(for: toolWindow) ?? false },
            report: { [weak self] isFocused in self?.updateFocus(toolWindow, isFocused: isFocused) },
            escape: { [weak self] in self?.returnFocusToEditor() ?? false }
        )
    }
}
