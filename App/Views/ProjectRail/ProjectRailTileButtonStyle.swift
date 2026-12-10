import SwiftUI

/// Draws a rail tile for its button: collapsed, the active bar, the plate (pressed, current or hovered, with the focus
/// ring) and the whole avatar with its badges on their rings in the rail's colour (`ProjectRailTileContent`);
/// expanded, the row with name, second line and trailing glyphs (`ProjectRailRowContent`). `onPress` runs on
/// mouse-down (the tile hides its hover hint at once; the switch itself stays on mouse-up).
struct ProjectRailTileButtonStyle: ButtonStyle {
    let item: ProjectRailItem
    let isCurrent: Bool
    let isHovered: Bool
    let isFocused: Bool
    var isExpanded = false
    /// G5-C: how the tile relates to a worktree, and how it joins the tile above (`ProjectRailJoin`).
    var role = ProjectRailEntry.Role.project
    var join = ProjectRailJoin.none
    /// Collapsed: the scale the tile is drawn at (`ProjectRailViewModel.tileScale`) and the rail's width it is centred
    /// in; `nil` keeps the environment's scale and the tile's design width.
    var tileScale: UIScale?
    var width: CGFloat?
    var onPress: () -> Void = {}
    @Environment(\.uiScale) private var scale

    func makeBody(configuration: Configuration) -> some View {
        content(configuration: configuration)
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed {
                    onPress()
                }
            }
    }

    @ViewBuilder private func content(configuration: Configuration) -> some View {
        if isExpanded, case let .child(worktree) = role {
            ProjectRailChildRowContent(
                item: item, worktree: worktree, isCurrent: isCurrent, isHovered: isHovered,
                isPressed: configuration.isPressed, isFocused: isFocused
            )
        } else if isExpanded {
            ProjectRailRowContent(
                item: item,
                isCurrent: isCurrent,
                isHovered: isHovered,
                isPressed: configuration.isPressed,
                isFocused: isFocused,
                worktree: role.ownTileWorktree
            )
        } else {
            ProjectRailTileContent(
                item: item,
                isCurrent: isCurrent,
                isHovered: isHovered,
                isPressed: configuration.isPressed,
                isFocused: isFocused,
                role: role,
                join: join,
                width: width,
                tileScale: tileScale ?? scale
            )
            .environment(\.uiScale, tileScale ?? scale)
        }
    }
}
