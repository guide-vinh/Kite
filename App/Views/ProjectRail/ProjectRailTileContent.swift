import SwiftUI

/// A tile's drawing (52 × 40): the 3 × 20 accent bar flush with the rail's left edge when current, the 40 pt plate at
/// x 6, and the 32 pt avatar centred on it with its badges. Each badge's 2 pt ring is a hole in the avatar, and a bump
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
                    bumps: cutouts.map { $0.offsetBy(dx: avatarInset, dy: avatarInset) }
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
                cutouts: cutouts
            )
            .overlay {
                ProjectRailBadgesView(item: item)
            }
        }
        .frame(width: scale.length(Layout.projectRailWidth), height: scale.length(Layout.projectRailTileHeight))
        .overlay(alignment: .leading) {
            if isCurrent {
                ProjectRailActiveBar()
            }
        }
        .contentShape(Rectangle())
    }

    /// The avatar's inset in the plate (4 pt: 40 pt plate, 32 pt avatar).
    private var avatarInset: CGFloat {
        (scale.length(Layout.projectRailPlateSize) - scale.length(Layout.projectRailAvatarSize)) / 2
    }

    /// The badges' rings, in the avatar's coordinates: holes in the avatar, bumps on the plate.
    private var cutouts: [CGRect] {
        ProjectRailBadge.badges(for: item).map { $0.cutout(
            inAvatarOf: scale.length(Layout.projectRailAvatarSize),
            scale: scale
        ) }
    }

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.popover, style: .continuous)
    }
}
