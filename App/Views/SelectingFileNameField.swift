import SwiftUI

/// macOS 15+: the name field with an initial selection of `FileNamePrompt.baseNameRange` (for Rename, the name
/// without its extension; the whole text otherwise).
@available(macOS 15.0, *)
struct SelectingFileNameField: View {
    let prompt: FileNamePrompt
    let text: Binding<String>
    let isFocused: FocusState<Bool>.Binding

    @State private var selection: TextSelection?

    var body: some View {
        TextField(text: text, selection: $selection) {
            Text("nameSheet.field", tableName: "Workspace")
        }
        .focused(isFocused)
        .onAppear {
            selection = TextSelection(range: prompt.baseNameRange)
        }
    }
}
