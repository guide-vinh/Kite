import SwiftUI

/// Draws a rail tile for its button: collapsed, the active bar, the plate (pressed, current or hovered, with the focus
/// ring) and the avatar with its badges, whose cut-out rings take the colour behind them (`ProjectRailTileContent`);
/// expanded, the row with name, second line and trailing glyphs (`ProjectRailRowContent`).
struct ProjectRailTileButtonStyle: ButtonStyle {
    let item: ProjectRailItem
    let isCurrent: Bool
    let isHovered: Bool
    let isFocused: Bool
    var isExpanded = false

    func makeBody(configuration: Configuration) -> some View {
        if isExpanded {
            ProjectRailRowContent(
                item: item,
                isCurrent: isCurrent,
                isHovered: isHovered,
                isPressed: configuration.isPressed,
                isFocused: isFocused
            )
        } else {
            ProjectRailTileContent(
                item: item,
                isCurrent: isCurrent,
                isHovered: isHovered,
                isPressed: configuration.isPressed,
                isFocused: isFocused
            )
        }
    }
}
