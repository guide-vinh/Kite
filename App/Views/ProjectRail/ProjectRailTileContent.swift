import SwiftUI

/// A tile's drawing (52 × 40): the 3 × 20 accent bar flush with the rail's left edge when current, the 40 pt plate at
/// x 6, and the 32 pt avatar centred on it with its badges. No plate by default; the avatar is always in full colour.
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
            plateShape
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
                size: Layout.projectRailAvatarSize
            )
            .overlay {
                ProjectRailBadgesView(item: item, ringColor: plate ?? palette.railBackground)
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

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.projectRailPlateRadius, style: .continuous)
    }
}
