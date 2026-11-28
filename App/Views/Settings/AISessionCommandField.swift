import CoreKit
import SwiftUI

/// Settings > General > AI agents (`AIAgentsSettingsSection`): the Custom command field (the Keymap search field's
/// plate), the default command as its placeholder, and the validation error under it. A value that cannot be used is
/// shown here while the last valid one stays in effect (`GeneralSettingsViewModel`).
struct AISessionCommandField: View {
    @Binding var text: String
    let error: AISessionCommandError?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @State private var isFocused = false

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.settingsAISessionErrorGap)) {
            field
            if let error {
                errorRow(error.message(locale: locale))
            }
        }
        .padding(.horizontal, scale.length(Layout.settingsRowHorizontalPadding))
        .padding(.vertical, scale.length(Layout.settingsRowVerticalPadding))
        .frame(minHeight: scale.length(Layout.settingsRowHeight))
    }

    /// A red warning glyph, then the message in `secondaryLabel`: `systemRed` as text on the dark Settings card fell
    /// under 4.5:1 (RV-REL2, as `WorktreeNameSheet`). The message itself says what is wrong, so the glyph is hidden
    /// from VoiceOver.
    private func errorRow(_ message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.spacingXSmall)) {
            Image(systemName: SymbolName.error)
                .foregroundStyle(palette.systemRed)
                .accessibilityHidden(true)
            Text(verbatim: message)
                .foregroundStyle(palette.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .uiFont(Typography.settingsHint)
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
