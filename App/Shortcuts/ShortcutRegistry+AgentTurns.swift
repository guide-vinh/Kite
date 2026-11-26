import SwiftUI

/// Previous / Next Agent Turn (G7, FR-TERM-104), the same in both presets: ⌥⌘↑ / ⌥⌘↓, Previous / Next Prompt's ⌘↑ /
/// ⌘↓ with Option, since a turn is a finer step through the same transcript. Free in both presets (conflict tests) and
/// not reserved by the system. `.terminal` menu items (`TerminalBlockCommands`), enabled only while a terminal has
/// focus, so the editor keeps ⌥⌘↑ / ⌥⌘↓ elsewhere; a ⌘ key never reaches the program, so Claude Code and Codex lose
/// no key.
extension ShortcutRegistry {
    static let jumpToPreviousAgentTurn = Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.option, .command])
    static let jumpToNextAgentTurn = Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.option, .command])
}
