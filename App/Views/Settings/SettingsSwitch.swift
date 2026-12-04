import SwiftUI

/// The Floating Glass switch as one keyboard stop (piece E4): the `SettingsSwitchStyle` toggle, focusable, with the
/// 2 pt accent ring while it has the keyboard focus (`SettingsFocusRing`) and Space flipping it
/// (`SettingsControlKeys.switchKeys`). VoiceOver reads it as a switch named `title` with its on / off value (the
/// style's accessibility representation is a system `Toggle`). `control` marks it for Search Everywhere's Settings
/// navigation, which focuses it (`.settingsControl(_:)`).
struct SettingsSwitch: View {
    @Binding var isOn: Bool
    let title: Text
    var control: SettingsControl?
    @FocusState private var isFocused: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            title
        }
        .toggleStyle(SettingsSwitchStyle())
        .modifier(SettingsFocusRing(shape: Capsule(), isFocused: isFocused))
        .settingsFocusStop(label: title)
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: SettingsControlKeys.switchKeys) { _ in
            isOn.toggle()
            return .handled
        }
        .settingsControl(control)
    }
}
