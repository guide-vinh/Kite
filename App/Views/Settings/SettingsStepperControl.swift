import SwiftUI

/// A Settings row's number and its system stepper (Scrollback lines). In a disabled row both dim with the title: the
/// number takes the title's disabled colour and the stepper `SettingsControlStyle.systemControlOpacity` (review B-m6;
/// the system stepper alone dims only a little).
struct SettingsStepperControl: View {
    let value: Text
    let title: Text
    @Binding var number: Int
    let range: ClosedRange<Int>
    let step: Int
    /// The Search Everywhere target this stepper is (`SettingsControl`); `nil` for none.
    var control: SettingsControl?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: scale.length(Layout.settingsStepperGap)) {
            value
                .uiFont(Typography.settingsRowTitle)
                .monospacedDigit()
                .foregroundStyle(SettingsRowTextColors.title(in: palette, isEnabled: isEnabled))
            Stepper(value: $number, in: range, step: step) {
                title
            }
            .labelsHidden()
            .settingsControl(control)
            .opacity(SettingsControlStyle.systemControlOpacity(isEnabled: isEnabled))
            .accessibilityLabel(title)
            .accessibilityValue(value)
        }
    }
}
