import SwiftUI

/// The mask of the overflowing rail's scroll view: opaque, fading to clear over `Layout.projectRailScrollFadeHeight`
/// at the top and bottom edges (spec §2). Only its alpha matters; the colour is the opaque shell colour the rail
/// sits on (`ShellBackground`), so the fade never reads a token of its own.
struct ProjectRailScrollFade: View {
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [palette.clear, palette.shellBackground], startPoint: .top, endPoint: .bottom)
                .frame(height: Layout.projectRailScrollFadeHeight)
            palette.shellBackground
            LinearGradient(colors: [palette.shellBackground, palette.clear], startPoint: .top, endPoint: .bottom)
                .frame(height: Layout.projectRailScrollFadeHeight)
        }
    }
}
