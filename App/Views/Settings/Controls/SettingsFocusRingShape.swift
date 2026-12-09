import SwiftUI

/// A Settings control's focus-ring outline (`SettingsFocusRing`): `base`'s outline as a general path. SwiftUI keeps a
/// capsule's or rounded rectangle's outline as a rounded-rectangle primitive, and a window capture
/// (`NSView.cacheDisplay`) draws that primitive's stroke with flat bars at a capsule's round ends (Fix round 1, F2:
/// the Settings switch's ring); the same outline as a general path is drawn round.
struct SettingsFocusRingShape<Base: InsettableShape>: InsettableShape {
    let base: Base

    func path(in rect: CGRect) -> Path {
        Path(base.path(in: rect).cgPath)
    }

    func inset(by amount: CGFloat) -> SettingsFocusRingShape<Base.InsetShape> {
        SettingsFocusRingShape<Base.InsetShape>(base: base.inset(by: amount))
    }
}
