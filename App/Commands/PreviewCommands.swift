import SwiftUI

/// View > Markdown Preview (FR-EDIT-35): a checkmark item for the key project window's active tab, enabled only while
/// that tab shows a Markdown document; key from the current keymap (⇧⌘V in both presets). Search Everywhere's
/// Actions reads it from the real main menu like every other item.
///
/// Placement: its own group right after the editor's View items (Soft Wrap, Show Whitespace) and before View > Bigger.
/// SwiftUI stacks `CommandGroup(before: .toolbar)` groups so that a group declared later appears higher, so `KiteApp`
/// declares this one before `EditorViewCommands` (`MarkdownPreviewMenuTests`).
struct PreviewCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the item's key equivalent).
    let keymap: Keymap
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            Toggle(isOn: markdownPreview) {
                Text("preview.menu.markdownPreview", tableName: "Preview")
            }
            .keyboardShortcut(keymap.shortcut(for: .markdownPreview))
            .disabled(!(workspace?.editorTabs.canToggleMarkdownPreview ?? false))
            Divider()
        }
    }

    /// Checked while the active Markdown tab shows its preview; a change toggles it.
    private var markdownPreview: Binding<Bool> {
        Binding(
            get: { workspace?.editorTabs.isMarkdownPreviewShown ?? false },
            set: { _ in workspace?.editorTabs.toggleMarkdownPreviewOfActiveTab() }
        )
    }
}
