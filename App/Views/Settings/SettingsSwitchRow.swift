import SwiftUI

/// A Settings switch row (Floating Glass spec §2, 48 pt with a hint): the title over its hint, the Kite switch
/// (`SettingsSwitchStyle`) at the trailing edge. The switch carries the title as its accessibility label and the hint
/// as its hint.
struct SettingsSwitchRow: View {
    @Binding var isOn: Bool
    let title: Text
    var hint: Text?

    var body: some View {
        SettingsRow(title: title, hint: hint) {
            Toggle(isOn: $isOn) {
                title
            }
            .toggleStyle(SettingsSwitchStyle())
            .accessibilityLabel(title)
            .accessibilityHint(hint ?? Text(verbatim: ""))
        }
        .accessibilityElement(children: .contain)
    }
}
