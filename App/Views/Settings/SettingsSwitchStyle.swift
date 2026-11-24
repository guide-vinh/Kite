import SwiftUI

/// The Floating Glass switch (spec §9): an `AccentColor` track when on, the neutral off track when off or disabled
/// (`SettingsControlStyle.switchTrack`), a white knob with the chip shadow. Disabled, it shows off with the track at
/// its usual neutral strength and only the knob dimmed (review B-m6; the row's title dims too). The label is not drawn
/// (the row shows the title); it stays the accessibility label, and the control reads as a switch with the on / off
/// value it shows (off while disabled, review C-m6).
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
        let showsOn = SettingsControlStyle.switchShowsOn(isOn: isOn, isEnabled: isEnabled)
        Capsule()
            .fill(track(isOn: isOn))
            .frame(width: scale.length(Layout.switchWidth), height: scale.length(Layout.switchHeight))
            .overlay(alignment: showsOn ? .trailing : .leading) {
                Circle()
                    .fill(palette.onSelection)
                    .shadow(color: palette.chipShadow, radius: Elevation.chip.layerRadius, y: Elevation.chip.offsetY)
                    .frame(width: knob, height: knob)
                    .padding(scale.length(Layout.switchKnobInset))
                    .opacity(SettingsControlStyle.switchKnobOpacity(isEnabled: isEnabled))
            }
            .contentShape(Capsule())
            .onTapGesture {
                withAnimation(Motion.chipPress(reduceMotion: reduceMotion)) {
                    configuration.isOn.toggle()
                }
            }
            .accessibilityRepresentation {
                Toggle(isOn: spokenValue(showsOn: showsOn)) {
                    configuration.label
                }
            }
    }

    /// What VoiceOver reads: the drawn value, so a disabled switch reads off as it shows (review C-m6). Setting it
    /// sets the stored value (only an enabled switch can be set, and there both agree).
    private func spokenValue(showsOn: Bool) -> Binding<Bool> {
        let stored = configuration.$isOn
        return Binding(get: { showsOn }, set: { stored.wrappedValue = $0 })
    }

    private func track(isOn: Bool) -> Color {
        palette.asset(SettingsControlStyle.switchTrack(isOn: isOn, isEnabled: isEnabled))
            .opacity(SettingsControlStyle.switchTrackOpacity(isOn: isOn, isEnabled: isEnabled))
    }
}
