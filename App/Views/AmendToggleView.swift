import SwiftUI

/// The Amend toggle (git spec §6): a 26 × 16 switch and its label; on, a `SunFill` plate with the track and the label
/// in `SunText`; off, the Settings switch's neutral track. Disabled, only the label dims (UX2-27: dimming the track
/// too left it almost invisible in dark mode). Turning it on only asks: `CommitViewModel` opens the card.
struct AmendToggleView: View {
    let isOn: Bool
    let isEnabled: Bool
    let toggle: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: scale.length(Layout.amendToggleGap)) {
                track
                Text("git.commit.amend", tableName: "Git")
                    .uiFont(Typography.amendLabel)
                    .foregroundStyle(isOn ? palette.sunText : palette.secondaryLabel)
                    .opacity(isEnabled ? Layout.fullOpacity : Layout.amendDisabledOpacity)
                    .lineLimit(1)
            }
            .padding(.horizontal, scale.length(Layout.amendPlateHorizontalPadding))
            .padding(.vertical, scale.length(Layout.amendPlateVerticalPadding))
            .background(
                isOn ? palette.sunFill : palette.clear,
                in: RoundedRectangle(cornerRadius: Layout.amendPlateRadius, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(Text(verbatim: isOn ? "1" : "0"))
        .commitControlProbe(.amendToggle)
    }

    private var offTrack: Color {
        palette.asset(SettingsControlStyle.switchTrack(isOn: false))
            .opacity(SettingsControlStyle.switchTrackOpacity(isOn: false))
    }

    private var track: some View {
        let inset = scale.length(Layout.amendKnobInset)
        let height = scale.length(Layout.amendSwitchHeight)
        return Capsule()
            .fill(isOn ? palette.sunText : offTrack)
            .frame(width: scale.length(Layout.amendSwitchWidth), height: height)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(palette.onSelection)
                    .frame(width: height - 2 * inset, height: height - 2 * inset)
                    .padding(inset)
            }
    }
}
