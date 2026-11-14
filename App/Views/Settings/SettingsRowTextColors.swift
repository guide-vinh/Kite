import SwiftUI

/// The colours of a Settings row's title and hint (`SettingsRow`): `label` / `secondaryLabel` while the row's control
/// can be used, both `disabledLabel` while it cannot (e.g. Restore terminal output while Restore terminal tabs is
/// off), so the whole row reads as disabled, not only its switch.
enum SettingsRowTextColors {
    static func title(in palette: Palette, isEnabled: Bool) -> Color {
        isEnabled ? palette.label : palette.disabledLabel
    }

    static func hint(in palette: Palette, isEnabled: Bool) -> Color {
        isEnabled ? palette.secondaryLabel : palette.disabledLabel
    }
}
