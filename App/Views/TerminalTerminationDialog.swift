import SwiftUI

/// The window's Terminate / Cancel dialog for `TerminalTerminationPrompter.prompt` (closing a busy terminal tab, the
/// window, or quitting). The message lists the busy tabs' processes. Escape or a dismissal without a button cancels.
struct TerminalTerminationDialog: ViewModifier {
    let prompter: TerminalTerminationPrompter

    func body(content: Content) -> some View {
        content.confirmationDialog(
            Text(verbatim: prompter.prompt?.title() ?? ""),
            isPresented: isPresented,
            titleVisibility: .visible,
            presenting: prompter.prompt
        ) { _ in
            Button(role: .destructive) {
                prompter.answer(true)
            } label: {
                Text("terminal.terminate.confirm", tableName: "Terminal")
            }
            Button(role: .cancel) {
                prompter.answer(false)
            } label: {
                Text("terminal.terminate.cancel", tableName: "Terminal")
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
    /// Applies `TerminalTerminationDialog`.
    func terminalTerminationDialog(_ prompter: TerminalTerminationPrompter) -> some View {
        modifier(TerminalTerminationDialog(prompter: prompter))
    }
}
