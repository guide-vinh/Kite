import EditorKit

/// ⌃Tab / ⌃⇧Tab: the second keys of Show Next / Previous Tab. A menu item takes one key equivalent (⇧⌘] / ⇧⌘[ in
/// `EditorTabCommands`), so these are handled by the focused editor itself (EditorKit `EditorKeyCommand`); the keys
/// come from `ShortcutRegistry`. They act only while the editor has focus, which is when the editor sees them.
@MainActor
enum EditorTabKeyCommands {
    static func commands(for tabs: EditorTabsViewModel) -> [EditorKeyCommand] {
        [
            command(.selectNextTabAlternate) {
                await tabs.selectNextTab()
            },
            command(.selectPreviousTabAlternate) {
                await tabs.selectPreviousTab()
            },
        ]
    }

    private static func command(
        _ action: ShortcutAction,
        perform: @escaping @MainActor @Sendable () async -> Void
    ) -> EditorKeyCommand {
        let shortcut = ShortcutRegistry.shortcut(for: action)
        return EditorKeyCommand(key: shortcut.key, modifiers: shortcut.modifierFlags) {
            Task {
                await perform()
            }
        }
    }
}
