import CoreKit
@testable import Kite
import SwiftUI

/// The real AI Session command field over a `SettingsTextFieldModel`, or with `bare` only its `SettingsTextField`, so
/// a test can read the field's focus binding (`SettingsTextFieldTests`).
struct AISessionCommandFieldHost: View {
    @Bindable var model: SettingsTextFieldModel
    var bare = false

    var body: some View {
        if bare {
            SettingsTextField(
                text: $model.text, placeholder: AISessionCommand.defaultCommand, accessibilityLabel: "",
                isFocused: $model.isFocused
            )
        } else {
            AISessionCommandField(text: $model.text, errorMessage: model.errorMessage)
        }
    }
}
