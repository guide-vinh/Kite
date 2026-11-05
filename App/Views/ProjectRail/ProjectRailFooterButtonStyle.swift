import SwiftUI

/// Draws a rail footer control ("+", the recent projects menu, Expand / Collapse Rail) like a tile: the hover and
/// pressed plates around its glyph (collapsed) or its row (expanded), via `ProjectRailFooterButtonBody`, which tracks
/// the pointer itself.
struct ProjectRailFooterButtonStyle: ButtonStyle {
    let isExpanded: Bool

    func makeBody(configuration: Configuration) -> some View {
        ProjectRailFooterButtonBody(isPressed: configuration.isPressed, isExpanded: isExpanded) {
            configuration.label
        }
    }
}
