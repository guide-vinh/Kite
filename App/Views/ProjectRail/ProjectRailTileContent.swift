import SwiftUI

/// A tile's drawing (52 × 40 at its design size; in the rail it is as wide as the rail and drawn at the grown tile
/// scale, RAILCENTER): the 3 × 20 accent bar flush with the rail's left edge when current, the 40 pt plate centred,
/// and the 32 pt avatar centred on it with its badges. Each badge's 2 pt ring is a hole in the avatar, and a bump
/// of the plate when a plate is shown, so the badge sits fully on the plate (or, without a plate, on the glass) and the
/// ring is always exactly that surface. No plate by default (`ProjectRailPlate`: hover, pressed, current); the avatar
/// is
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
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    private var plate: ProjectRailPlate {
        .resolve(isCurrent: isCurrent, isHovered: isHovered, isPressed: isPressed)
    }

    var body: some View {
        ZStack {
            ProjectRailPlateView(
                plate: plate,
                shape: ProjectRailPlateShape(
                    bumps: cutouts.map { plateBump($0) }
                )
            )
            .frame(width: scale.length(Layout.projectRailPlateSize), height: scale.length(Layout.projectRailPlateSize))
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
                cutouts: cutouts
            )
            .overlay {
                ProjectRailBadgesView(item: item, role: role)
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

    /// A badge's ring in the plate's coordinates: offset by the avatar's inset, and for a child scaled about the
    /// avatar's centre as its avatar is (`scaleEffect`), so the bump stays under its badge.
    private func plateBump(_ cutout: CGRect) -> CGRect {
        let factor = isChild ? Layout.projectRailChildScale : 1
        let centre = scale.length(Layout.projectRailAvatarSize) / 2
        let scaled = CGRect(
            x: centre + (cutout.minX - centre) * factor, y: centre + (cutout.minY - centre) * factor,
            width: cutout.width * factor, height: cutout.height * factor
        )
        return scaled.offsetBy(dx: avatarInset, dy: avatarInset)
    }

    /// The avatar's inset in the plate (4 pt: 40 pt plate, 32 pt avatar).
    private var avatarInset: CGFloat {
        (scale.length(Layout.projectRailPlateSize) - scale.length(Layout.projectRailAvatarSize)) / 2
    }

    /// The badges' rings, in the avatar's coordinates: holes in the avatar, bumps on the plate.
    private var cutouts: [CGRect] {
        ProjectRailBadge.badges(for: item, role: role).map { $0.cutout(
            inAvatarOf: scale.length(Layout.projectRailAvatarSize),
            scale: scale
        ) }
    }

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.popover, style: .continuous)
    }
}
