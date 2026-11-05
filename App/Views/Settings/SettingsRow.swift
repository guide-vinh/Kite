import SwiftUI

/// One row of a Settings group (Floating Glass spec §2): the title (13, `Label`) and an optional hint under it (11,
/// `SecondaryLabel`), the control at the trailing edge. 40 pt high, 48 pt with a hint (taller when the hint wraps).
struct SettingsRow<Control: View>: View {
    let title: Text
    var hint: Text?
    @ViewBuilder let control: Control
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Layout.settingsRowControlGap) {
            VStack(alignment: .leading, spacing: Layout.settingsSwitchRowTextSpacing) {
                title
                    .font(Typography.settingsRowTitle)
                    .foregroundStyle(palette.label)
                if let hint {
                    hint
                        .font(Typography.settingsHint)
                        .foregroundStyle(palette.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            control
                .fixedSize()
        }
        .padding(.horizontal, Layout.settingsRowHorizontalPadding)
        .padding(.vertical, hint == nil ? 0 : Layout.settingsRowVerticalPadding)
        .frame(minHeight: hint == nil ? Layout.settingsRowHeight : Layout.settingsSwitchRowHeight)
    }
}
