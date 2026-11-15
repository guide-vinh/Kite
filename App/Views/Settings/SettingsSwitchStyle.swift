import SwiftUI

/// The Floating Glass switch (spec §9): an `AccentColor` track when on, the neutral off track when off or disabled
/// (`SettingsControlStyle.switchTrack`), a white knob with the chip shadow; disabled at 0.5. The label is not drawn
/// (the row shows the title); it stays the accessibility label, and the control reads as a switch with its on / off
/// value.
struct SettingsSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        SettingsSwitchBody(configuration: configuration)
    }
}

private struct SettingsSwitchBody: View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isOn = configuration.isOn
        let knob = scale.length(Layout.switchHeight) - 2 * scale.length(Layout.switchKnobInset)
        Capsule()
            .fill(track(isOn: isOn))
            .frame(width: scale.length(Layout.switchWidth), height: scale.length(Layout.switchHeight))
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(palette.onSelection)
                    .shadow(color: palette.chipShadow, radius: Elevation.chip.layerRadius, y: Elevation.chip.offsetY)
                    .frame(width: knob, height: knob)
                    .padding(scale.length(Layout.switchKnobInset))
            }
            .opacity(isEnabled ? Layout.fullOpacity : Layout.iconButtonDisabledOpacity)
            .contentShape(Capsule())
            .onTapGesture {
                withAnimation(Motion.chipPress(reduceMotion: reduceMotion)) {
                    configuration.isOn.toggle()
                }
            }
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) {
                    configuration.label
                }
            }
    }

    private func track(isOn: Bool) -> Color {
        palette.asset(SettingsControlStyle.switchTrack(isOn: isOn, isEnabled: isEnabled))
            .opacity(SettingsControlStyle.switchTrackOpacity(isOn: isOn, isEnabled: isEnabled))
    }
}
