import SwiftUI

/// A Settings switch row (Floating Glass spec §2, 48 pt): the title (`Label`) over a one-line hint (`SecondaryLabel`),
/// the switch at the trailing edge. The switch carries the title as its accessibility label and the hint as its hint.
struct SettingsSwitchRow: View {
    @Binding var isOn: Bool
    let title: Text
    let hint: Text
    @Environment(\.palette) private var palette

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: Layout.settingsSwitchRowTextSpacing) {
                title
                    .foregroundStyle(palette.label)
                hint
                    .font(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityHidden(true)
            Spacer(minLength: Layout.spacingLarge)
            Toggle(isOn: $isOn) {
                title
            }
            .toggleStyle(.switch)
            .labelsHidden()
            .accessibilityLabel(title)
            .accessibilityHint(hint)
        }
        .frame(minHeight: Layout.settingsSwitchRowHeight)
    }
}
