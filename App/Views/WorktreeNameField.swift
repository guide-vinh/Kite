import SwiftUI

/// The worktree sheet's branch name field, focused when the sheet opens with its whole text selected (a field that
/// gains focus selects all of it, as the file name sheet's field does on macOS 14). Return creates.
struct WorktreeNameField: View {
    @Bindable var prompt: WorktreeNamePromptViewModel
    let submit: () -> Void

    @FocusState private var isFocused: Bool
    @Environment(\.locale) private var locale

    var body: some View {
        TextField(text: $prompt.name) {
            Text(verbatim: WorktreeSheetText.fieldLabel(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
        }
        .textFieldStyle(.roundedBorder)
        .uiFont(Typography.body) // Follows the UI text size as the rest of the sheet does.
        .disableAutocorrection(true)
        .focused($isFocused)
        .accessibilityIdentifier(WorktreeNameSheet.AccessibilityID.field)
        .onSubmit(submit)
        .onChange(of: prompt.name) {
            prompt.nameChanged()
        }
        .onAppear {
            isFocused = true
        }
    }
}
