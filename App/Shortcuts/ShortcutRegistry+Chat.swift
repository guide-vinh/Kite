import SwiftUI

/// ⌃⌘C, View > Toggle Chat (CHATVIEW, PO 2026-12-02), the same in both presets: C for chat, beside ⌃⌘P (Switch
/// Project). ⌘C is Copy and ⌥⌘C Copy Clean; ⌃⌘C is free in both presets (conflict tests), not reserved, and has no
/// system default. A `.global` menu item: the terminal declines every key equivalent, so it reaches the menu with a
/// terminal focused and never reaches the running program (Claude Code gets ⌃C alone, never with ⌘).
extension ShortcutRegistry {
    static let toggleChat = Shortcut(key: "c", modifiers: [.control, .command])
}
