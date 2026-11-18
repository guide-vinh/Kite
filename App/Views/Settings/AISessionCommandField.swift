import CoreKit
import SwiftUI

/// Settings > General > AI agents (`AIAgentsSettingsSection`): the Custom command field (the Keymap search field's plate), the default command as its
/// placeholder, and the validation error under it. A value that cannot be used is shown here while the last valid one
/// stays in effect (`GeneralSettingsViewModel`).
struct AISessionCommandField: View {
    @Binding var text: String
    let errorMessage: String?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @State private var isFocused = false

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.settingsAISessionErrorGap)) {
            field
            if let errorMessage {
                Text(verbatim: errorMessage)
                    .uiFont(Typography.settingsHint)
                    .foregroundStyle(palette.systemRed)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, scale.length(Layout.settingsRowHorizontalPadding))
        .padding(.vertical, scale.length(Layout.settingsRowVerticalPadding))
        .frame(minHeight: scale.length(Layout.settingsRowHeight))
    }

    private var field: some View {
        let plate = RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        // The group's title names it; the label is for VoiceOver.
        let label = String(
            localized: "settings.general.aiSession.field", table: "Settings",
            bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )
        return SettingsTextField(
            text: $text,
            placeholder: AISessionCommand.defaultCommand,
            accessibilityLabel: label,
            isFocused: $isFocused,
            disablesAutocorrection: true
        )
        .padding(.horizontal, scale.length(Layout.settingsTextFieldHorizontalPadding))
        .frame(height: scale.length(Layout.settingsTextFieldHeight))
        .background(palette.asset(SettingsControlStyle.textFieldFill), in: plate)
        .overlay {
            plate.strokeBorder(palette.asset(SettingsControlStyle.textFieldEdge), lineWidth: Layout.hairlineWidth)
        }
        .modifier(SettingsFocusRing(shape: plate, isFocused: isFocused))
    }
}
