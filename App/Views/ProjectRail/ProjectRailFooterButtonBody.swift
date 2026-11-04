import SwiftUI

/// A footer control's body with its own hover state: the hover plate fades over `Timing.projectRailHoverFade` (none
/// with Reduce Motion), as on the tiles.
struct ProjectRailFooterButtonBody<Label: View>: View {
    let isPressed: Bool
    let isExpanded: Bool
    @ViewBuilder let label: Label
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ProjectRailFooterButtonContent(isHovered: isHovered, isPressed: isPressed, isExpanded: isExpanded) {
            label
        }
        .onHover { isHovered = $0 }
        .animation(Motion.railHover(reduceMotion: reduceMotion), value: isHovered)
    }
}
