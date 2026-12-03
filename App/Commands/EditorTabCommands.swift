import SwiftUI

/// Window > Show Previous Tab (⇧⌘[) and Show Next Tab (⇧⌘]) for the key project window's editor tabs, as in Safari
/// and Xcode. Enabled only while that window's editor (or a terminal tab of its strip) has keyboard focus and another
/// tab exists
/// (`EditorTabSwitchRouter`), so the keys reach the terminal everywhere else. ⌃Tab / ⌃⇧Tab are the same commands,
/// handled by the focused editor (`EditorTabKeyCommands`).
struct EditorTabCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(after: .windowArrangement) {
            Divider()
            item("editor.menu.previousTab", shortcut: .selectPreviousTab) { tabs in
                await tabs.selectPreviousTab()
            }
            item("editor.menu.nextTab", shortcut: .selectNextTab) { tabs in
                await tabs.selectNextTab()
            }
        }
    }

    private var isEnabled: Bool {
        guard let workspace else {
            return false
        }
        let tabs = workspace.editorTabs
        // TERMTAB: a terminal tab of the strip with the keyboard counts as the strip's editor.
        let stripFocused = tabs.isEditorFocused
            || tabs.isTerminalFocused(focusedTerminalID: workspace.terminal.focusedTabID)
        return EditorTabSwitchRouter.isEnabled(editorFocused: stripFocused, tabCount: tabs.tabs.count)
    }

    private func item(
        _ title: LocalizedStringKey,
        shortcut: ShortcutAction,
        action: @escaping @MainActor (EditorTabsViewModel) async -> Void
    ) -> some View {
        Button {
            guard isEnabled, let tabs = workspace?.editorTabs else { return }
            Task {
                await action(tabs)
            }
        } label: {
            Text(title, tableName: "Editor")
        }
        .keyboardShortcut(keymap.shortcut(for: shortcut))
        .disabled(!isEnabled)
    }
}
