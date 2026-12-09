import SwiftUI

/// The Floating Glass segmented control (spec §9; Fable's piece D review): a `TabStripBackground` track with a
/// `Separator` edge (radius `Layout.Radius.group`) and one item per option (11.5, `SecondaryLabel`); the selected item
/// is a raised chip (`ChipFill`, `ChipHighlight`, chip shadow; radius `Layout.Radius.segment`) with 600 `Label` text.
///
/// One keyboard stop, like `NSSegmentedControl` (piece E4): with the keyboard focus it shows the 2 pt accent ring
/// (`SettingsFocusRing`) and the arrow keys move the selection (`SettingsControlKeys`). A click picks an item.
/// VoiceOver sees a native segmented picker named `label`: a radio group whose selected option is its value, inside
/// the keyboard stop named `label` (`SettingsFocusStop`).
struct SettingsSegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let title: (Value) -> Text
    let label: Text
    @FocusState private var isFocused: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        SettingsSegmentedTrack(selection: $selection, options: options, title: title, isFocused: isFocused)
            .opacity(isEnabled ? Layout.fullOpacity : Layout.iconButtonDisabledOpacity) // Dims like the switch.
            .accessibilityRepresentation {
                Picker(selection: $selection) {
                    ForEach(options, id: \.self) { option in
                        title(option).tag(option)
                    }
                } label: {
                    label
                }
                .pickerStyle(.segmented)
            }
            // After the representation (AUDIT3 ST15): the focus stop contains the picker, so the focus lands on it.
            .settingsFocusStop(label: label, value: title(selection))
            .focused($isFocused)
            .focusEffectDisabled()
            .onKeyPress(keys: SettingsControlKeys.segmentedKeys) { press in
                guard let step = SettingsControlKeys.step(for: press.key) else {
                    return .ignored
                }
                selection = SettingsControlKeys.option(from: selection, in: options, step: step)
                return .handled
            }
    }
}
