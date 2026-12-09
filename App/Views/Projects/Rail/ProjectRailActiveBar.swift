import SwiftUI

/// The current project's 3 × 20 accent bar, flush with the rail's left edge (trailing corners rounded), in both the
/// collapsed tile and the expanded row.
struct ProjectRailActiveBar: View {
    @Environment(\.palette) private var palette

    var body: some View {
        UnevenRoundedRectangle(
            bottomTrailingRadius: Layout.projectRailActiveBarRadius,
            topTrailingRadius: Layout.projectRailActiveBarRadius
        )
        .fill(palette.accent)
        .frame(width: Layout.projectRailActiveBarSize.width, height: Layout.projectRailActiveBarSize.height)
    }
}
