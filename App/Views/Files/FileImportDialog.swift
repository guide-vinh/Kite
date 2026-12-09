import SwiftUI

/// The window's Replace / Keep Both / Cancel dialog for a dropped item whose name is taken (`FileImportPrompter`).
/// Escape or a dismissal without a button cancels. While more items follow, the answer can be given for all of them.
struct FileImportDialog: View {
    @Bindable var prompter: FileImportPrompter
    @Environment(\.locale) private var locale

    var body: some View {
        Color.clear
            .confirmationDialog(
                Text(verbatim: title),
                isPresented: isPresented,
                titleVisibility: .visible,
                presenting: prompter.question
            ) { _ in
                Button {
                    prompter.answer(.keepBoth)
                } label: {
                    Text("import.conflict.keepBoth", tableName: "Workspace")
                }
                .keyboardShortcut(.defaultAction)
                Button(role: .destructive) {
                    prompter.answer(.replace)
                } label: {
                    Text("import.conflict.replace", tableName: "Workspace")
                }
                Button(role: .cancel) {
                    prompter.answer(.cancel)
                } label: {
                    Text("import.conflict.cancel", tableName: "Workspace")
                }
            } message: { _ in
                Text("import.conflict.message", tableName: "Workspace")
            }
            .modifier(ApplyToAllToggle(prompter: prompter))
    }

    private var title: String {
        prompter.question?.title(bundle: LocalizedBundle.bundle(for: locale), locale: locale) ?? ""
    }

    /// A dismissal answers Cancel one turn later, so a button's own answer (given in the same event) wins.
    private var isPresented: Binding<Bool> {
        Binding(
            get: { prompter.question != nil },
            set: { shown in
                guard !shown else { return }
                let id = prompter.question?.id
                Task { @MainActor in
                    prompter.dismissed(id)
                }
            }
        )
    }

    /// The dialog's checkbox, only while it has something to apply to.
    private struct ApplyToAllToggle: ViewModifier {
        @Bindable var prompter: FileImportPrompter

        func body(content: Content) -> some View {
            if prompter.question?.hasMore == true {
                content.dialogSuppressionToggle(
                    Text("import.conflict.applyToAll", tableName: "Workspace"), isSuppressed: $prompter.appliesToAll
                )
            } else {
                content
            }
        }
    }
}
