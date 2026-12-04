import SwiftUI

/// The window's dialog for `UpdateWaitPrompter.prompt` (UPDATEWAIT): before an update relaunch, the tabs that still
/// run commands, and Update When They Finish (default, Return) / Update Now / Later (Escape, or a dismissal).
struct UpdateWaitDialog: ViewModifier {
    let prompter: UpdateWaitPrompter

    func body(content: Content) -> some View {
        content.confirmationDialog(
            Text(verbatim: prompter.prompt?.title() ?? ""),
            isPresented: isPresented,
            titleVisibility: .visible,
            presenting: prompter.prompt
        ) { _ in
            Button {
                prompter.answer(.whenTheyFinish)
            } label: {
                Text("update.wait.whenTheyFinish", tableName: "Terminal")
            }
            .keyboardShortcut(.defaultAction)
            Button(role: .destructive) {
                prompter.answer(.now)
            } label: {
                Text("update.wait.now", tableName: "Terminal")
            }
            Button(role: .cancel) {
                prompter.answer(.later)
            } label: {
                Text("update.wait.later", tableName: "Terminal")
            }
        } message: { prompt in
            Text(verbatim: prompt.message())
        }
    }

    /// Shown while a prompt is pending. A dismissal answers Later one turn later, so a button's own answer (given in
    /// the same event) wins.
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
    /// Applies `UpdateWaitDialog`.
    func updateWaitDialog(_ prompter: UpdateWaitPrompter) -> some View {
        modifier(UpdateWaitDialog(prompter: prompter))
    }
}
