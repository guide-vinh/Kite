import SwiftUI

/// A tile's drawing (52 × 40): the 3 × 20 accent bar flush with the rail's left edge when current, the 40 pt plate at
/// x 6, and the 32 pt avatar centred on it with its badges. Each badge's 2 pt ring is a hole in the avatar, and a bump
/// of the plate when a plate is shown, so the badge sits fully on the plate (or, without a plate, on the rail) and the
/// ring is always exactly that surface. No plate by default; the avatar is always in full colour.
struct ProjectRailTileContent: View {
    let item: ProjectRailItem
    let isCurrent: Bool
    let isHovered: Bool
    let isPressed: Bool
    let isFocused: Bool
    @Environment(\.palette) private var palette

    /// The plate's fill, or `nil` for none: pressed, then current, then hovered.
    private var plate: Color? {
        if isPressed {
            return palette.selectionUnfocused
        }
        if isCurrent {
            return palette.railActive
        }
        return isHovered ? palette.railHover : nil
    }

    var body: some View {
        ZStack {
            ProjectRailPlateShape(bumps: cutouts.map { $0.offsetBy(dx: Self.avatarInset, dy: Self.avatarInset) })
                .fill(plate ?? palette.clear)
                .frame(width: Layout.projectRailPlateSize, height: Layout.projectRailPlateSize)
                .overlay {
                    if isFocused {
                        plateShape.strokeBorder(palette.accent, lineWidth: Layout.projectRailFocusRingWidth)
                    }
                }
            ProjectRailAvatarView(
                initials: item.initials,
                avatar: item.avatar,
                size: Layout.projectRailAvatarSize,
                cutouts: cutouts
            )
            .overlay {
                ProjectRailBadgesView(item: item)
            }
        }
        .frame(width: Layout.projectRailWidth, height: Layout.projectRailTileHeight)
        .overlay(alignment: .leading) {
            if isCurrent {
                UnevenRoundedRectangle(
                    bottomTrailingRadius: Layout.projectRailActiveBarRadius,
                    topTrailingRadius: Layout.projectRailActiveBarRadius
                )
                .fill(palette.accent)
                .frame(width: Layout.projectRailActiveBarSize.width, height: Layout.projectRailActiveBarSize.height)
            }
        }
        .contentShape(Rectangle())
    }

    /// The avatar's inset in the plate (4 pt: 40 pt plate, 32 pt avatar).
    private static let avatarInset = (Layout.projectRailPlateSize - Layout.projectRailAvatarSize) / 2

    /// The badges' rings, in the avatar's coordinates: holes in the avatar, bumps on the plate.
    private var cutouts: [CGRect] {
        ProjectRailBadge.badges(for: item).map { $0.cutout(inAvatarOf: Layout.projectRailAvatarSize) }
    }

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.projectRailPlateRadius, style: .continuous)
    }
}
