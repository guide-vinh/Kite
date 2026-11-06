/// Decides whether File > Move to Trash (⌘⌫) is enabled.
///
/// Only while the file tree list has keyboard focus and a row is selected. While a terminal view or the editor (a
/// text view) has focus the item is disabled, so ⌘⌫ never trashes anything from there: a disabled item's key
/// equivalent is not performed and the key reaches the focused view (the editor deletes to the start of the line).
/// `switcherOpen`: the project switcher's card has the keyboard and uses ⌘⌫ itself, whatever the tree's focus last
/// said.
enum TrashCommandRouter {
    static func isEnabled(
        treeFocused: Bool,
        terminalFocused: Bool,
        editorFocused: Bool,
        hasSelection: Bool,
        switcherOpen: Bool = false
    ) -> Bool {
        treeFocused && !terminalFocused && !editorFocused && hasSelection && !switcherOpen
    }
}
