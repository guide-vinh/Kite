import SwiftUI

/// The window's Save (Save All) / Don't Save / Cancel dialog for `UnsavedChangesPrompter.prompt` (closing editor tabs,
/// closing the window, quitting); several files are listed in the message. Escape or a dismissal without a button
/// cancels.
struct UnsavedChangesDialog: ViewModifier {
    let prompter: UnsavedChangesPrompter

    func body(content: Content) -> some View {
        content.confirmationDialog(
            Text(verbatim: prompter.prompt?.title() ?? ""),
            isPresented: isPresented,
            titleVisibility: .visible,
            presenting: prompter.prompt
        ) { prompt in
            Button {
                prompter.answer(.save)
            } label: {
                Text(verbatim: prompt.saveTitle())
            }
            .keyboardShortcut(.defaultAction)
            Button(role: .destructive) {
                prompter.answer(.dontSave)
            } label: {
                Text("editor.dialog.dontSave", tableName: "Editor")
            }
            Button(role: .cancel) {
                prompter.answer(.cancel)
            } label: {
                Text("editor.dialog.cancel", tableName: "Editor")
            }
        } message: { prompt in
            Text(verbatim: prompt.message())
        }
    }

    /// Shown while a prompt is pending. A dismissal answers Cancel one turn later, so a button's own answer (given
    /// in the same event) wins.
    private var isPresented: Binding<Bool> {
        Binding(
            get: { prompter.prompt != nil },
            set: { shown in
                guard !shown else { return }
                let id = prompter.prompt?.id
                Task { @MainActor in
                    prompter.dismissed(id)
                }
            }
        )
    }
}

extension View {
    /// Applies `UnsavedChangesDialog`.
    func unsavedChangesDialog(_ prompter: UnsavedChangesPrompter) -> some View {
        modifier(UnsavedChangesDialog(prompter: prompter))
    }
}
