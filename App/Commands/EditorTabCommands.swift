import SwiftUI

/// Window > Show Previous Tab (⇧⌘[) and Show Next Tab (⇧⌘]) for the key project window's editor tabs, as in Safari
/// and Xcode. Enabled only while that window's editor (or a terminal tab of its strip) has keyboard focus and another
/// tab exists
/// (`EditorTabSwitchRouter`), so the keys reach the terminal everywhere else. ⌃Tab / ⌃⇧Tab are the same commands,
/// handled by the focused editor (`EditorTabKeyCommands`).
///
/// SPLIT: Window > Split Right (⌘\; "Move Tab to Other Pane" while split) sends the key window's active editor tab to
/// the other pane, enabled while it can go (`WorkspaceViewModel.canSplitActiveEditorTab`); Focus Left / Right Pane
/// (⌃⌘← / ⌃⌘→) give that pane the keyboard, enabled while split and the pane does not have it.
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
            Divider()
            paneItem(splitTitle, shortcut: .splitEditorTab, isEnabled: workspace?.canSplitActiveEditorTab ?? false) {
                $0.splitActiveEditorTab()
            }
            paneItem("editor.menu.focusLeftPane", shortcut: .focusLeftEditorPane, isEnabled: canFocus(.primary)) {
                $0.focusEditorPane(.primary)
            }
            paneItem("editor.menu.focusRightPane", shortcut: .focusRightEditorPane, isEnabled: canFocus(.secondary)) {
                $0.focusEditorPane(.secondary)
            }
        }
    }

    /// Split Right while the key window's editor area is one pane, Move Tab to Other Pane while it is split.
    private var splitTitle: LocalizedStringKey {
        workspace?.editorTabs.isSplit == true ? "editor.menu.moveTabToOtherPane" : "editor.menu.splitRight"
    }

    private func canFocus(_ pane: EditorPane) -> Bool {
        workspace?.editorTabs.canFocus(pane) ?? false
    }

    private func paneItem(
        _ title: LocalizedStringKey,
        shortcut: ShortcutAction,
        isEnabled: Bool,
        action: @escaping @MainActor (WorkspaceViewModel) -> Task<Void, Never>?
    ) -> some View {
        Button {
            guard isEnabled, let workspace else { return }
            _ = action(workspace) // Runs on its own; the menu does not wait.
        } label: {
            Text(title, tableName: "Editor")
        }
        .keyboardShortcut(keymap.shortcut(for: shortcut))
        .disabled(!isEnabled)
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
