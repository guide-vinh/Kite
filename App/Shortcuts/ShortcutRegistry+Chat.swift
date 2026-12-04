import SwiftUI

/// ⌃⌘C, View > Toggle Chat (CHATVIEW, PO 2026-12-02), the same in both presets: C for chat, beside ⌃⌘P (Switch
/// Project). ⌘C is Copy and ⌥⌘C Copy Clean; ⌃⌘C is free in both presets (conflict tests), not reserved, and has no
/// system default. A `.global` menu item: the terminal declines every key equivalent, so it reaches the menu with a
/// terminal focused and never reaches the running program (Claude Code gets ⌃C alone, never with ⌘).
extension ShortcutRegistry {
    static let toggleChat = Shortcut(key: "c", modifiers: [.control, .command])

    // The Chat composer's own keys (CHATSEND), fixed in every preset and acting only while the composer has the
    // keyboard (`ChatComposerKeyAction`), like the sessions board card's ⌘↩: no keymap action, so they shadow nothing
    // elsewhere (⌘↩ commits only in the Changes list). ↩ sends and ⇧↩ (or ⌥↩) adds a line; ⌘↩ sends too. ⌘. is the
    // macOS "stop" key and the Stop button's: it presses Esc in the session. Esc alone does nothing in the composer.
    static let chatSend = Shortcut(key: KeyEquivalent.return.character, modifiers: [])
    static let chatSendAlternate = Shortcut(key: KeyEquivalent.return.character, modifiers: [.command])
    static let chatNewline = Shortcut(key: KeyEquivalent.return.character, modifiers: [.shift])
    static let chatNewlineAlternate = Shortcut(key: KeyEquivalent.return.character, modifiers: [.option])
    static let chatStop = Shortcut(key: ".", modifiers: [.command])
}
