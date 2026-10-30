import SwiftUI

/// The name sheet's text field, focused when the sheet opens. On macOS 15+ Rename preselects the name without its
/// extension (`SelectingFileNameField`); on macOS 14 SwiftUI has no text selection API, so the whole name is
/// selected (the system default when a field gains focus).
struct FileNameField: View {
    let prompt: FileNamePrompt
    let text: Binding<String>
    let submit: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        Group {
            if #available(macOS 15.0, *) {
                SelectingFileNameField(prompt: prompt, text: text, isFocused: $isFocused)
            } else {
                TextField(text: text) {
                    Text("nameSheet.field", tableName: "Workspace")
                }
                .focused($isFocused)
            }
        }
        .textFieldStyle(.roundedBorder)
        .onSubmit(submit)
        .onAppear {
            isFocused = true
        }
    }
}
