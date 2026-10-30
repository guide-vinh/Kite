/// Decides whether File > Move to Trash (⌘⌫) is enabled.
///
/// Only while the file tree list has keyboard focus and a row is selected. While a terminal view has focus the item
/// is disabled, so ⌘⌫ never trashes anything from the terminal (a disabled item performs no action; see
/// `docs/slp/reports/14-tree-context-menu.md` for whether the key then reaches the terminal).
enum TrashCommandRouter {
    static func isEnabled(treeFocused: Bool, terminalFocused: Bool, hasSelection: Bool) -> Bool {
        treeFocused && !terminalFocused && hasSelection
    }
}
