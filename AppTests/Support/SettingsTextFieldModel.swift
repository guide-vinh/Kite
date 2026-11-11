import Observation

/// What a Settings text field under test is bound to (`SettingsTextFieldTests`).
@MainActor
@Observable
final class SettingsTextFieldModel {
    var text = "claude"
    var errorMessage: String?
    var isFocused = false
}
