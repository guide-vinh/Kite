import SwiftUI

/// Draws a rail tile for its button: the active bar, the plate (pressed, current or hovered, with the focus ring) and
/// the avatar with its badges, whose cut-out rings take the colour behind them.
struct ProjectRailTileButtonStyle: ButtonStyle {
    let item: ProjectRailItem
    let isCurrent: Bool
    let isHovered: Bool
    let isFocused: Bool

    func makeBody(configuration: Configuration) -> some View {
        ProjectRailTileContent(
            item: item,
            isCurrent: isCurrent,
            isHovered: isHovered,
            isPressed: configuration.isPressed,
            isFocused: isFocused
        )
    }
}
