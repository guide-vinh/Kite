import CoreKit
import SwiftUI

/// Settings > General > AI Session: the command field (the Keymap search field's plate), the default command as its
/// placeholder, and the validation error under it. A value that cannot be used is shown here while the last valid one
/// stays in effect (`GeneralSettingsViewModel`).
struct AISessionCommandField: View {
    @Binding var text: String
    let errorMessage: String?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @FocusState private var isFocused: Bool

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
        return TextField(
            text: $text,
            prompt: Text(verbatim: AISessionCommand.defaultCommand)
                .foregroundStyle(palette.asset(SettingsControlStyle.textFieldPlaceholder))
        ) {
            Text("settings.general.aiSession.field", tableName: "Settings")
        }
        .textFieldStyle(.plain)
        .autocorrectionDisabled()
        .uiFont(Typography.settingsRowTitle)
        .foregroundStyle(palette.asset(SettingsControlStyle.textFieldText))
        .labelsHidden() // The group's title names it; the hidden label stays for VoiceOver.
        .focused($isFocused)
        .focusEffectDisabled()
        .padding(.horizontal, scale.length(Layout.settingsTextFieldHorizontalPadding))
        .frame(height: scale.length(Layout.settingsTextFieldHeight))
        .background(palette.asset(SettingsControlStyle.textFieldFill), in: plate)
        .overlay {
            plate.strokeBorder(palette.asset(SettingsControlStyle.textFieldEdge), lineWidth: Layout.hairlineWidth)
        }
        .modifier(SettingsFocusRing(shape: plate, isFocused: isFocused))
    }
}
