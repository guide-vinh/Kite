import SwiftUI

/// The inline field a terminal pill shows while it is being renamed (FR-TERM-17): prefilled with the pill's current
/// name and focused (AppKit selects the whole text when the field takes the keyboard). Return commits, Escape cancels,
/// and losing the keyboard (a click elsewhere) commits. An empty name clears the custom name (the view model decides).
struct TerminalTabRenameField: View {
    let initialName: String
    let onCommit: (String) -> Void
    let onCancel: () -> Void

    @State private var name = ""
    @State private var isFinished = false
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(text: $name) {
            Text("terminal.tab.renameField", tableName: "Terminal")
        }
        .textFieldStyle(.plain)
        .lineLimit(1)
        .focused($isFocused)
        .onSubmit(commit)
        .onExitCommand(perform: cancel)
        .onChange(of: isFocused) { _, focused in
            if !focused {
                commit()
            }
        }
        .onAppear {
            name = initialName
            isFocused = true
        }
    }

    private func commit() {
        guard !isFinished else {
            return
        }
        isFinished = true
        onCommit(name)
    }

    private func cancel() {
        guard !isFinished else {
            return
        }
        isFinished = true
        onCancel()
    }
}
