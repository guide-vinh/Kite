import SwiftUI

/// The shell's glass (Floating Glass): the native sidebar material (vibrancy, active-state dimming) with the theme tint
/// layered over it at `Palette.sidebarTintOpacity`. Drawn behind the rail column, the sidebar and the shell around the
/// floating panels, one layer per region. With Reduce Transparency on (`\.reducesTransparency`, live) it is the flat
/// `ShellBackground` colour instead: the same colour the contrast guard measures for the material
/// (`docs/design/themes/shell.py`).
struct SidebarBackground: View {
    @Environment(\.palette) private var palette
    @Environment(\.reducesTransparency) private var reducesTransparency

    var body: some View {
        Group {
            if reducesTransparency {
                palette.shellBackground
            } else {
                ZStack {
                    MaterialBackground(material: Palette.sidebarMaterial)
                    palette.sidebarTint
                        .opacity(Palette.sidebarTintOpacity)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
