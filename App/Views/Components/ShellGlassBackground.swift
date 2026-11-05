import SwiftUI

/// The Floating Glass shell (spec §3), drawn under the whole window content (`WorkspaceView`): the rail and the
/// sidebar and the gutters around the floating panels have no background of their own (Kite's own split view draws no
/// sidebar surface and no divider, `WorkspaceColumnsView`), so this one surface shows through them with no seam.
///
/// - Glass: the `underWindowBackground` material (behind-window blending, following the window's active state) with
///   the theme's `SidebarTint` at `Palette.sidebarTintOpacity`, then the `ShellGlow` sky at the top.
/// - Flat (the system's Reduce Transparency, live, or Settings > Appearance > Transparency off): `ShellBackground`
///   with the same glow; the material view is not created.
/// - High Contrast: `ShellBackground` (the theme's `SidebarTint`) alone: no material, no glow.
///
/// The flat colour is the one the contrast guard measures for the material (`docs/design/themes/shell.py`).
struct ShellGlassBackground: View {
    @Environment(\.palette) private var palette
    @Environment(\.reducesTransparency) private var reducesTransparency
    @Environment(\.usesTransparency) private var usesTransparency

    var body: some View {
        let style = ShellGlassStyle.resolve(
            theme: palette.theme,
            systemReducesTransparency: reducesTransparency,
            usesTransparency: usesTransparency
        )
        ZStack(alignment: .top) {
            if style.usesMaterial {
                MaterialBackground(material: Palette.shellMaterial)
                palette.sidebarTint
                    .opacity(Palette.sidebarTintOpacity)
            } else {
                palette.shellBackground
            }
            if style.drawsGlow {
                glow
            }
        }
        .accessibilityHidden(true)
    }

    /// `ShellGlow` held from the window's top edge for `Layout.shellGlowHoldFraction` of `Layout.shellGlowHeight`,
    /// then fading to clear at that height.
    private var glow: some View {
        LinearGradient(
            stops: [
                .init(color: palette.shellGlow, location: 0),
                .init(color: palette.shellGlow, location: Layout.shellGlowHoldFraction),
                .init(color: palette.shellGlow.opacity(0), location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: Layout.shellGlowHeight)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
