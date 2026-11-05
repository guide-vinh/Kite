import EditorKit

/// Delete Line's key (⌘⌫ in JetBrains, unbound in Kite classic): an editor key command of the focused editor
/// (EditorKit `EditorKeyCommand`), not a menu key equivalent, because File > Move to Trash has the same key for the
/// file tree (contexts disjoint, `ShortcutContext.editor`). The editor runs its key commands only while it is the
/// first responder, so the key deletes lines only there; unbound, the key keeps the text view's own meaning (⌘⌫
/// deletes to the start of the line).
@MainActor
enum EditorLineKeyCommands {
    static func commands(for buffer: EditorBuffer, keymap: Keymap) -> [EditorKeyCommand] {
        guard let shortcut = keymap.shortcut(for: .deleteLine) else {
            return []
        }
        return [
            EditorKeyCommand(key: shortcut.key, modifiers: shortcut.modifierFlags) {
                buffer.perform(.deleteLine)
            },
        ]
    }
}
