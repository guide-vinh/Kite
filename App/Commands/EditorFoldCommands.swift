import EditorKit
import SwiftUI

/// View > Fold, Unfold, Fold All and Unfold All (code folding, step 44 item 5) for the key project window's active
/// editor; keys from the current keymap. Folding changes only what is shown, so the items are enabled like Go to
/// Line… (a focused editor with a document, read-only files too) and disabled elsewhere, so their keys reach the
/// terminal and the tree. The editor applies them (`EditorBuffer.performFold(_:)`); folds are per tab while it is open
/// and never saved.
///
/// Placement: a `CommandGroup(before: .toolbar)` declared between `PreviewCommands` and `EditorViewCommands`
/// (`KiteApp`), so in the View menu it sits under Soft Wrap and Show Whitespace and above Markdown Preview.
struct EditorFoldCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            foldItem("editor.menu.fold", .fold, shortcut: .foldRegion)
            foldItem("editor.menu.unfold", .unfold, shortcut: .unfoldRegion)
            foldItem("editor.menu.foldAll", .foldAll, shortcut: .foldAll)
            foldItem("editor.menu.unfoldAll", .unfoldAll, shortcut: .unfoldAll)
            Divider()
        }
    }

    private var tabs: EditorTabsViewModel? {
        workspace?.editorTabs
    }

    private var canFold: Bool {
        EditorLineCommandRouter.canGoToLine(
            editorFocused: tabs?.isEditorFocused ?? false, document: tabs?.activeEditor?.document
        )
    }

    private func foldItem(
        _ title: LocalizedStringKey,
        _ action: EditorFoldAction,
        shortcut: ShortcutAction
    ) -> some View {
        Button {
            guard canFold else { return } // Re-checked at click time: focus may have moved since.
            tabs?.activeEditor?.document?.buffer.performFold(action)
        } label: {
            Text(title, tableName: "Editor")
        }
        .keyboardShortcut(keymap.shortcut(for: shortcut))
        .disabled(!canFold)
    }
}
