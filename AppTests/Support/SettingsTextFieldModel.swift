import CoreKit
import Observation

/// What a Settings text field under test is bound to (`SettingsTextFieldTests`).
@MainActor
@Observable
final class SettingsTextFieldModel {
    var text = "claude"
    var error: AISessionCommandError?
    var isFocused = false
}
