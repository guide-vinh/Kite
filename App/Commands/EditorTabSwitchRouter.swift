/// Decides whether Show Next Tab / Show Previous Tab (⇧⌘] / ⇧⌘[, and ⌃Tab / ⌃⇧Tab in the editor) are enabled.
///
/// Only while the active editor tab's editor has keyboard focus and there is another tab to go to. Otherwise the
/// menu items are disabled, so their keys reach the focused view (the terminal, the tree).
enum EditorTabSwitchRouter {
    static func isEnabled(editorFocused: Bool, tabCount: Int) -> Bool {
        editorFocused && tabCount > 1
    }
}
