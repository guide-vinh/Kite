import SwiftUI

/// A SwiftUI level-1 floating panel (Floating Glass spec §4): an opaque `ContentBackground` sheet with radius
/// `Layout.Radius.panel`, a 1 pt inner `PanelStroke`, the contact shadow (`ChipShadow`, `Elevation.panelContact`) and
/// the ambient shadow (`PanelShadow`, resting or focused). The Welcome recents card (focused level) and the Settings
/// body (resting level) use it; the editor and terminal panels are AppKit (`FloatingPanelView`). High Contrast's
/// shadow tokens are clear, so the stroke alone carries the level there.
struct FloatingCardBackground: View {
    /// Draws the focused ambient shadow (`Elevation.panelFocused`) instead of the resting one.
    var isFocused = false
    @Environment(\.palette) private var palette

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.panel, style: .continuous)
    }

    var body: some View {
        let ambient = isFocused ? Elevation.panelFocused : Elevation.panelResting
        shape
            .fill(palette.contentBackground)
            .shadow(
                color: palette.asset(.panelShadow),
                radius: ambient.layerRadius,
                y: ambient.offsetY
            )
            .shadow(
                color: palette.chipShadow,
                radius: Elevation.panelContact.layerRadius,
                y: Elevation.panelContact.offsetY
            )
            .overlay {
                shape.strokeBorder(palette.panelStroke, lineWidth: Layout.panelStrokeWidth)
            }
            .accessibilityHidden(true)
    }
}
