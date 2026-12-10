import SwiftUI

/// The keyboard focus ring of a Floating Glass Settings control (spec §9 "focus"): a 2 pt `AccentColor` ring outside
/// `shape`, drawn while `isFocused` (the control's own `@FocusState`). The control turns the system's focus effect off,
/// so this is the only ring. The outline is a general path (`SettingsFocusRingShape`), so a capsule's ring stays round.
struct SettingsFocusRing<RingShape: InsettableShape>: ViewModifier {
    let shape: RingShape
    let isFocused: Bool
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content.overlay {
            if isFocused {
                SettingsFocusRingShape(
                    base: shape.inset(by: -(Layout.settingsFocusRingGap + Layout.settingsFocusRingWidth))
                )
                .strokeBorder(palette.asset(SettingsControlStyle.focusRing), lineWidth: Layout.settingsFocusRingWidth)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}
