import SwiftUI

/// The branch button's plate (git spec §1, `BranchButtonPlateState`), radius `Layout.Radius.crumb`: the fill, the
/// raised chip's edge and shadow while the popup is up, and the 2 pt `AccentColor` ring outside it with keyboard focus.
struct BranchButtonStyle: ButtonStyle {
    let isOpen: Bool
    let isFocused: Bool
    let isHovered: Bool
    /// A fixed look (`\.branchButtonPlateOverride`, snapshot evidence of hover, pressed and focus).
    var override: BranchButtonPlateState?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let state = override ?? BranchButtonPlateState.resolve(
            isOpen: isOpen, isPressed: configuration.isPressed, isFocused: isFocused, isHovered: isHovered
        )
        return configuration.label
            .background { BranchButtonPlate(state: state) }
            .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.crumb, style: .continuous))
            .animation(Motion.chipPress(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
