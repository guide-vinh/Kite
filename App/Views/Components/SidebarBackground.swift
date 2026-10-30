import SwiftUI

/// The Kite Sky sidebar surface: the native sidebar material (vibrancy, active-state dimming) with the sky tint
/// layered over it at `Palette.sidebarTintOpacity`.
struct SidebarBackground: View {
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            MaterialBackground(material: Palette.sidebarMaterial)
            palette.sidebarTint
                .opacity(Palette.sidebarTintOpacity)
        }
        .accessibilityHidden(true)
    }
}
