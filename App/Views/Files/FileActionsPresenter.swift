import SwiftUI

/// Presents the file actions' name sheet (New File…, New Folder…, Rename…) and the Move to Trash confirmation (one
/// dialog for several items, naming their count, TREEMULTI-A).
/// Nothing is trashed unless the dialog's destructive button is chosen. "Move to Trash" is the default button, so
/// Return confirms (as in Xcode and VS Code: the item can be put back from the Trash); Esc cancels (ADR 2026-12-11
/// trash-confirm-default).
struct FileActionsPresenter: ViewModifier {
    let actions: FileTreeActionsViewModel

    func body(content: Content) -> some View {
        content
            .sheet(item: promptBinding) { presented in
                FileNameSheet(
                    prompt: actions.namePrompt ?? presented,
                    text: promptText,
                    confirm: { Task { await actions.confirmPrompt() } },
                    cancel: actions.cancelPrompt
                )
            }
            .confirmationDialog(
                trashTitle(actions.pendingTrash),
                isPresented: trashBinding,
                titleVisibility: .visible,
                presenting: actions.pendingTrash
            ) { request in
                Button(role: .destructive) {
                    Task { await actions.confirmTrash(request) }
                } label: {
                    Text("trash.confirm.button", tableName: "Workspace")
                }
                .keyboardShortcut(.defaultAction)
                Button(role: .cancel, action: actions.cancelTrash) {
                    Text("trash.confirm.cancel", tableName: "Workspace")
                }
            } message: { request in
                if request.items.count > 1 {
                    Text("trash.confirm.messageMany", tableName: "Workspace")
                } else {
                    Text("trash.confirm.message", tableName: "Workspace")
                }
            }
    }

    private func trashTitle(_ request: TrashRequest?) -> Text {
        let count = request?.items.count ?? 0
        guard count > 1 else {
            return Text("trash.confirm.title \(request?.displayName ?? "")", tableName: "Workspace")
        }
        return Text("trash.confirm.titleMany \(count)", tableName: "Workspace")
    }

    private var promptText: Binding<String> {
        Binding(
            get: { actions.namePrompt?.text ?? "" },
            set: { actions.updatePromptText($0) }
        )
    }

    private var promptBinding: Binding<FileNamePrompt?> {
        Binding(
            get: { actions.namePrompt },
            set: { newValue in
                if newValue == nil {
                    actions.cancelPrompt()
                }
            }
        )
    }

    /// Dismissing the dialog any other way cancels; a confirmed request is passed to `confirmTrash(_:)` directly,
    /// so the order of the dismissal and the button action does not matter.
    private var trashBinding: Binding<Bool> {
        Binding(
            get: { actions.pendingTrash != nil },
            set: { isPresented in
                if !isPresented {
                    actions.cancelTrash()
                }
            }
        )
    }
}
