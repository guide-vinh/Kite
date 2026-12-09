import SwiftUI

/// One row of a Settings group (Floating Glass spec §2): the title (13, `Label`) and an optional hint under it (11,
/// `SecondaryLabel`), the control at the trailing edge. 40 pt high, 48 pt with a hint (taller when the hint wraps).
/// Disabled (`.disabled(_:)` on the row or a parent), the title and hint dim too (`SettingsRowTextColors`).
struct SettingsRow<Control: View>: View {
    let title: Text
    var hint: Text?
    @ViewBuilder let control: Control
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: scale.length(Layout.settingsRowControlGap)) {
            VStack(alignment: .leading, spacing: scale.length(Layout.settingsSwitchRowTextSpacing)) {
                title
                    .uiFont(Typography.settingsRowTitle)
                    .foregroundStyle(SettingsRowTextColors.title(in: palette, isEnabled: isEnabled))
                if let hint {
                    hint
                        .uiFont(Typography.settingsHint)
                        .foregroundStyle(SettingsRowTextColors.hint(in: palette, isEnabled: isEnabled))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            control
                .fixedSize()
        }
        .padding(.horizontal, scale.length(Layout.settingsRowHorizontalPadding))
        .padding(.vertical, hint == nil ? 0 : scale.length(Layout.settingsRowVerticalPadding))
        .frame(minHeight: scale.length(hint == nil ? Layout.settingsRowHeight : Layout.settingsSwitchRowHeight))
    }
}
