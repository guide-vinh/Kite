import EditorKit

/// ⌃Tab / ⌃⇧Tab: the second keys of Show Next / Previous Tab. A menu item takes one key equivalent (⇧⌘] / ⇧⌘[ in
/// `EditorTabCommands`), so these are handled by the focused editor itself (EditorKit `EditorKeyCommand`); the keys
/// come from the current keymap (an unbound action adds no command). They act only while the editor has focus,
/// which is when the editor sees them.
@MainActor
enum EditorTabKeyCommands {
    static func commands(for tabs: EditorTabsViewModel, keymap: Keymap) -> [EditorKeyCommand] {
        [
            command(.selectNextTabAlternate, keymap: keymap) {
                await tabs.selectNextTab()
            },
            command(.selectPreviousTabAlternate, keymap: keymap) {
                await tabs.selectPreviousTab()
            },
        ].compactMap(\.self)
    }

    private static func command(
        _ action: ShortcutAction,
        keymap: Keymap,
        perform: @escaping @MainActor @Sendable () async -> Void
    ) -> EditorKeyCommand? {
        guard let shortcut = keymap.shortcut(for: action) else {
            return nil
        }
        return EditorKeyCommand(key: shortcut.key, modifiers: shortcut.modifierFlags) {
            Task {
                await perform()
            }
        }
    }
}
