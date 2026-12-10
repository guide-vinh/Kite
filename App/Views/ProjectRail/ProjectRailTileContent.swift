import SwiftUI

/// A tile's drawing (52 × 40 at its design size; in the rail it is as wide as the rail and drawn at the grown tile
/// scale, RAILCENTER): the 3 × 20 accent bar flush with the rail's left edge when current, the 40 pt plate centred,
/// and the 32 pt avatar centred on it with its badges. The plate and the avatar are always whole rounded squares; the
/// badges sit over the avatar's corners with a thin ring in the rail's colour (ADR 2026-12-02
/// rail-badges-without-cut-outs). No plate by default (`ProjectRailPlate`: hover, pressed, current); the avatar is
/// always in full colour.
struct ProjectRailTileContent: View {
    let item: ProjectRailItem
    let isCurrent: Bool
    let isHovered: Bool
    let isPressed: Bool
    let isFocused: Bool
    /// G5-C: `.worktree` adds the branch disc; `.child` draws the avatar smaller (at most two marks).
    var role = ProjectRailEntry.Role.project
    /// For a child: the line to its main repository's tile or a sibling's above (a sibling's avatar is smaller, so the
    /// line is longer); none when the overflow drew it away from its group.
    var join = ProjectRailJoin.none
    /// The rail's width the tile is centred in; `nil`: the tile's design width (`Layout.projectRailWidth`).
    var width: CGFloat?
    /// The scale the whole tile is drawn at (the grown tile scale in the rail, RAILCENTER); `nil`: the environment's.
    /// Passed down to the initials and the badges rather than read from the environment under the tile: in a project
    /// window (`ProjectSlotHost`) an environment override set around the tile did not reach them (RAILINITIALS).
    var tileScale: UIScale?
    @Environment(\.uiScale) private var environmentScale
    @Environment(\.palette) private var palette

    private var scale: UIScale {
        tileScale ?? environmentScale
    }

    private var plate: ProjectRailPlate {
        .resolve(isCurrent: isCurrent, isHovered: isHovered, isPressed: isPressed)
    }

    var body: some View {
        ZStack {
            ProjectRailPlateView(plate: plate, shape: plateShape)
                .frame(
                    width: scale.length(Layout.projectRailPlateSize),
                    height: scale.length(Layout.projectRailPlateSize)
                )
                .overlay {
                    if isFocused {
                        plateShape.strokeBorder(palette.accent, lineWidth: Layout.projectRailFocusRingWidth)
                    }
                }
            ProjectRailAvatarView(
                initials: item.initials,
                avatar: item.avatar,
                size: scale.length(Layout.projectRailAvatarSize),
                projectURL: item.url,
                scale: scale
            )
            .overlay {
                // The avatar's own scale, passed down: the badges are laid out on exactly this avatar.
                ProjectRailBadgesView(item: item, role: role, scale: scale)
            }
            .scaleEffect(isChild ? Layout.projectRailChildScale : 1)
        }
        .overlay(alignment: .top) {
            if join != .none {
                connector
            }
        }
        .frame(
            width: width ?? scale.length(Layout.projectRailWidth), height: scale.length(Layout.projectRailTileHeight)
        )
        .overlay(alignment: .leading) {
            if isCurrent {
                ProjectRailActiveBar()
            }
        }
        .contentShape(Rectangle())
    }

    private var isChild: Bool {
        role.isChild
    }

    /// The line from the bottom of the avatar above (through the gap) to the top of this child's smaller avatar.
    private var connector: some View {
        let tile = scale.length(Layout.projectRailTileHeight)
        let avatar = scale.length(Layout.projectRailAvatarSize)
        let own = (tile - avatar * Layout.projectRailChildScale) / 2
        let aboveAvatar = join == .sibling ? avatar * Layout.projectRailChildScale : avatar
        let above = (tile - aboveAvatar) / 2 + scale.length(Layout.projectRailTileGap)
        return Rectangle()
            .fill(palette.separator)
            .frame(width: Layout.projectRailChildConnectorWidth, height: above + own)
            .offset(y: -above)
            .allowsHitTesting(false)
    }

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.popover, style: .continuous)
    }
}
