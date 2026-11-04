import SwiftUI

/// Draws a rail footer button ("+" and the recent projects menu) like a tile: a 32 × 32 hit area with the hover and
/// pressed plates (`ProjectRailFooterButtonContent`). The hover state comes from the footer, which tracks the pointer.
struct ProjectRailFooterButtonStyle: ButtonStyle {
    let isHovered: Bool

    func makeBody(configuration: Configuration) -> some View {
        ProjectRailFooterButtonContent(isHovered: isHovered, isPressed: configuration.isPressed) {
            configuration.label
        }
    }
}
