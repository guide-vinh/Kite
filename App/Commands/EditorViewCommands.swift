import SwiftUI

/// View > Soft Wrap and View > Show Whitespace (checkmark items, no default shortcut: decided for step 44).
///
/// Soft Wrap is the key project window's active tab's own (per tab, remembered with the tabs; a new tab follows
/// Settings > Editor > Soft wrap by default) and is disabled without a text document. Show Whitespace is app-wide
/// (`editor.showsWhitespace`, also in Settings > Editor) and always enabled. Both are read from the real main menu by
/// Search Everywhere's Actions like every other item.
///
/// Placement: a `CommandGroup(before: .toolbar)`; SwiftUI shows such groups declared later higher up, so in the View
/// menu this group sits under the tool window items and above Markdown Preview (`PreviewCommands`, declared before it)
/// and the code font group (View: Tool Windows, —, Soft Wrap, Show Whitespace, —, Markdown Preview, —, Bigger…).
struct EditorViewCommands: Commands {
    let appearance: AppearanceSettingsViewModel
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            Toggle(isOn: softWrap) {
                Text("editor.menu.softWrap", tableName: "Editor")
            }
            .disabled(!(workspace?.editorTabs.canToggleSoftWrap ?? false))
            Toggle(isOn: showsWhitespace) {
                Text("editor.menu.showWhitespace", tableName: "Editor")
            }
            Divider()
        }
    }

    /// Checked while the active tab wraps; a change toggles it (rather than setting the value).
    private var softWrap: Binding<Bool> {
        Binding(
            get: { workspace?.editorTabs.activeTabWrapsLines ?? false },
            set: { _ in workspace?.editorTabs.toggleSoftWrapOfActiveTab() }
        )
    }

    private var showsWhitespace: Binding<Bool> {
        Binding(
            get: { appearance.editor.showsWhitespace },
            set: { appearance.editor.showsWhitespace = $0 }
        )
    }
}
