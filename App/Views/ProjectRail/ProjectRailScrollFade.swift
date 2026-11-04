import SwiftUI

/// The mask of the overflowing rail's scroll view: opaque, fading to clear over `Layout.projectRailScrollFadeHeight`
/// at the top and bottom edges (spec §2). Only its alpha matters; the colour is any opaque palette colour.
struct ProjectRailScrollFade: View {
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [palette.clear, palette.railBackground], startPoint: .top, endPoint: .bottom)
                .frame(height: Layout.projectRailScrollFadeHeight)
            palette.railBackground
            LinearGradient(colors: [palette.railBackground, palette.clear], startPoint: .top, endPoint: .bottom)
                .frame(height: Layout.projectRailScrollFadeHeight)
        }
    }
}
