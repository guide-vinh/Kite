/// The key of View > Markdown Preview (step 44 item 7), the same in both presets.
extension ShortcutRegistry {
    /// ⇧⌘V, VS Code's Markdown: Open Preview. Free in both presets (`Keymap.conflicts()`, `ShortcutRegistryTests`)
    /// and not a system key: Paste is ⌘V and Paste and Match Style ⌥⇧⌘V. JetBrains' ⇧⌘V is Paste from History, which
    /// Kite does not have. A menu item, so it reaches the menu before the editor and the terminal; the item is disabled
    /// unless the active tab shows a Markdown document, so elsewhere the key goes on to the focused view (neither the
    /// editor nor the terminal binds it).
    static let markdownPreview = Shortcut(key: "v", modifiers: [.command, .shift])
}
