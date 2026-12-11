import CoreKit
import SwiftUI

/// The Command History's questions in a project window (FR-TERM-21): the Clear History confirmation (destructive
/// button; Cancel is the default button, so Return and Esc cancel: a cleared history cannot be put back, unlike a
/// Move to Trash, ADR 2026-12-11 trash-confirm-default; a dismissal cancels, nothing is deleted) and the alert of a
/// failed remove or clear. A view of its own (placed in the window's background), so it never shares a view with the
/// window's other confirmation dialogs.
struct CommandHistoryDialogs: View {
    let viewModel: CommandHistoryViewModel
    let projectName: String
    @Environment(\.locale) private var locale

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .confirmationDialog(
                Text(verbatim: CommandHistoryText.clearTitle(project: projectName, bundle: bundle, locale: locale)),
                isPresented: confirmation,
                titleVisibility: .visible
            ) {
                Button(role: .destructive) {
                    viewModel.confirmClear()
                } label: {
                    Text("terminal.history.clear.confirm", tableName: "Terminal")
                }
                Button(role: .cancel, action: viewModel.cancelClear) {
                    Text("terminal.history.clear.cancel", tableName: "Terminal")
                }
                .keyboardShortcut(.defaultAction)
            } message: {
                Text("terminal.history.clear.message", tableName: "Terminal")
            }
            .alert(
                Text(verbatim: CommandHistoryText.title(bundle: bundle, locale: locale)),
                isPresented: failure
            ) {
                Button(action: viewModel.dismissFailure) {
                    Text("terminal.history.failure.ok", tableName: "Terminal")
                }
            } message: {
                Text(verbatim: viewModel.failure.map { ErrorMessage.text($0, locale: locale) } ?? "")
            }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    /// Dismissing the dialog any other way cancels; the destructive button clears directly.
    private var confirmation: Binding<Bool> {
        Binding(
            get: { viewModel.isConfirmingClear },
            set: { shown in
                if !shown {
                    viewModel.cancelClear()
                }
            }
        )
    }

    private var failure: Binding<Bool> {
        Binding(
            get: { viewModel.failure != nil },
            set: { shown in
                if !shown {
                    viewModel.dismissFailure()
                }
            }
        )
    }
}
