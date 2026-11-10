/// The zoom target for the key project window's workspace (`\.workspace` in the menu commands): its terminal panel's
/// and its editor's focus reports. No workspace (Welcome, Settings or no window key): both sizes.
@MainActor
extension CodeFontZoomTarget {
    init(focusIn workspace: WorkspaceViewModel?) {
        self = Self.forFocus(
            terminalFocused: workspace?.terminal.isTerminalFocused ?? false,
            editorFocused: workspace?.editorTabs.isEditorFocused ?? false
        )
    }
}
