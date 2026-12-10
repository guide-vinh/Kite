import SwiftUI

/// "Mark resolved anyway?" (review B-m7), placed in the project window's background so it shows whether the click
/// came from the diff header's chip or a Changes row. Mark Resolved marks the files as they are; Cancel, Esc or a
/// dismissal marks nothing.
struct GitMarkResolvedDialog: View {
    let changes: GitChangesViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .confirmationDialog(
                Text(verbatim: DiffChipText.confirmTitle(bundle: bundle, locale: locale)),
                isPresented: isPresented,
                titleVisibility: .visible,
                presenting: changes.markResolvedQuestion
            ) { question in
                Button {
                    changes.confirmMarkResolved(question) // The presented question: safe if the dismissal ran first.
                } label: {
                    Text("git.markResolved.confirm.button", tableName: "Git")
                }
                Button(role: .cancel, action: changes.cancelMarkResolved) {
                    Text("git.markResolved.confirm.cancel", tableName: "Git")
                }
            } message: { question in
                Text(verbatim: DiffChipText.confirmMessage(question.remaining, bundle: bundle, locale: locale))
            }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    /// Dismissing the dialog any other way cancels.
    private var isPresented: Binding<Bool> {
        Binding(
            get: { changes.markResolvedQuestion != nil },
            set: { shown in
                if !shown, changes.markResolvedQuestion != nil {
                    changes.cancelMarkResolved()
                }
            }
        )
    }
}
