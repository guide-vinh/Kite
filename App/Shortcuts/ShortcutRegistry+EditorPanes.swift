import SwiftUI

/// The editor split's keys (SPLIT, ADR 2026-12-04 editor-split-panes), the same in both presets. ⌘\ is VS Code's Split
/// Editor key; here it sends the active tab to the other pane (Split Right while unsplit). ⌃⌘← / ⌃⌘→ give the keyboard
/// to the left / right pane, ⌃⌘ like Kite's other window-level keys (⌃⌘T, ⌃⌘C). None of them is bound in either
/// preset or reserved (conflict tests), and macOS has no default shortcut on them. `.global` menu items: the terminal
/// declines every key equivalent, so they act with a terminal focused and never reach the running program.
extension ShortcutRegistry {
    static let splitEditorTab = Shortcut(key: "\\", modifiers: [.command])
    static let focusLeftEditorPane = Shortcut(key: KeyEquivalent.leftArrow.character, modifiers: [.control, .command])
    static let focusRightEditorPane = Shortcut(
        key: KeyEquivalent.rightArrow.character, modifiers: [.control, .command]
    )
}
