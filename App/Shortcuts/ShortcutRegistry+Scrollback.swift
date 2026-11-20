import SwiftUI

/// The terminal's scrollback keys (KX-03, Supervisor decision "Scrollback keys"), the same in both presets: ⌘PgUp /
/// ⌘PgDn page the focused terminal's view, ⌘Home / ⌘End go to the top / back to live. iTerm2's keys; Terminal.app
/// pages with PgUp / PgDn alone, which Kite keeps sending to the program (`TerminalKeyRouting`), and a ⌘ key never
/// reaches the program, so these cost it no key. `.terminal` menu items (`TerminalBlockCommands`), enabled only while a
/// terminal has focus, so the editor keeps ⌘PgUp / ⌘PgDn / ⌘Home / ⌘End elsewhere. No other binding of either preset
/// uses them and none is reserved (`Keymap.conflicts()`, `TerminalScrollbackShortcutTests`).
extension ShortcutRegistry {
    static let scrollbackPageUp = Shortcut(key: KeyEquivalent.pageUp.character, modifiers: [.command])
    static let scrollbackPageDown = Shortcut(key: KeyEquivalent.pageDown.character, modifiers: [.command])
    static let scrollbackTop = Shortcut(key: KeyEquivalent.home.character, modifiers: [.command])
    static let scrollbackBottom = Shortcut(key: KeyEquivalent.end.character, modifiers: [.command])
}
