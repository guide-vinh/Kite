/// ⌃⌘T, File > Move Terminal Tab to Editor Area / to Panel (TERMTAB, 0.1.8), the same in both presets: T for terminal,
/// beside ⌃⌘C (Toggle Chat), next to ⌘T (New Terminal Tab), ⇧⌘T (New AI Session), ⌃⇧⌘T and ⌃⌥⌘T. Free in both
/// presets (conflict tests), not reserved, and macOS has no default shortcut on it. A `.global` menu item: the terminal
/// declines every key equivalent, so it reaches the menu with a terminal focused and never reaches the running program.
extension ShortcutRegistry {
    static let moveTerminalTab = Shortcut(key: "t", modifiers: [.control, .command])
}
