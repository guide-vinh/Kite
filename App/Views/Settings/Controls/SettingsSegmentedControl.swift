import SwiftUI

/// The Floating Glass segmented control (spec §9; Fable's piece D review): a `TabStripBackground` track with a
/// `Separator` edge (radius `Layout.Radius.group`) and one item per option (11.5, `SecondaryLabel`); the selected item
/// is a raised chip (`ChipFill`, `ChipHighlight`, chip shadow; radius `Layout.Radius.segment`) with 600 `Label` text.
///
/// One keyboard stop, like `NSSegmentedControl` (piece E4): with the keyboard focus it shows the 2 pt accent ring
/// (`SettingsFocusRing`) and the arrow keys move the selection (`SettingsControlKeys`). A click picks an item.
/// Assistive apps see a radio group whose radio buttons are the drawn items, frame for frame
/// (`SettingsSegmentedAccessibility`, SEGAX), inside the keyboard stop named `label` whose value is the selected option
/// (`SettingsFocusStop`). Titles are strings, so the accessibility segments carry the same text the items draw.
struct SettingsSegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let title: (Value) -> String
    let label: Text
    @FocusState private var isFocused: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        SettingsSegmentedTrack(selection: $selection, options: options, title: title, isFocused: isFocused)
            .opacity(isEnabled ? Layout.fullOpacity : Layout.iconButtonDisabledOpacity) // Dims like the switch.
            // The focus stop contains the radio group, so the focus lands on it (AUDIT3 ST15).
            .settingsFocusStop(label: label, value: Text(verbatim: title(selection)))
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
