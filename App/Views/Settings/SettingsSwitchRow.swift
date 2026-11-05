import SwiftUI

/// A Settings switch row (Floating Glass spec §2, 48 pt with a hint): the title over its hint, the Kite switch
/// (`SettingsSwitch`) at the trailing edge. The switch carries the title as its accessibility label and the hint
/// as its hint.
struct SettingsSwitchRow: View {
    @Binding var isOn: Bool
    let title: Text
    var hint: Text?
    /// The Settings control Search Everywhere can focus (the switch itself takes the focus).
    var control: SettingsControl?

    var body: some View {
        SettingsRow(title: title, hint: hint) {
            SettingsSwitch(isOn: $isOn, title: title, control: control)
                .accessibilityLabel(title)
                .accessibilityHint(hint ?? Text(verbatim: ""))
        }
        .accessibilityElement(children: .contain)
    }
}
