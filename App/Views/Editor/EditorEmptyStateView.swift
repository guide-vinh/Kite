import SwiftUI

/// The editor panel with no file open and nothing selected (Floating Glass spec §2, handoff item 10): the pane stack
/// with key cap hints whose keys come from the active keymap preset (`ShortcutRegistry`): ⇧⇧ Search everywhere,
/// Open file, Open folder. The tab band
/// with its trailing buttons stays above it (`WorkspaceView`).
struct EditorEmptyStateView: View {
    /// The hints, in order (pure, for tests).
    static var hints: [EmptyStateHint] {
        [
            EmptyStateHint(
                key: .fixed(.searchEverywhere),
                title: Text("editor.empty.hint.searchEverywhere", tableName: "Editor")
            ),
            EmptyStateHint(key: .action(.quickOpen), title: Text("editor.empty.hint.openFile", tableName: "Editor")),
            EmptyStateHint(key: .action(.openFolder), title: Text("editor.empty.hint.openFolder", tableName: "Editor")),
        ]
    }

    var body: some View {
        EmptyStateView(
            style: .pane,
            systemImage: SymbolName.editorEmpty,
            title: Text("editor.empty.title", tableName: "Editor"),
            message: Text("editor.empty.message", tableName: "Editor"),
            hints: Self.hints
        )
    }
}
