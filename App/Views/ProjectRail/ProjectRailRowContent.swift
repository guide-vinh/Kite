import SwiftUI

/// An expanded row's drawing (212 × 40, render 03): the 3 × 20 accent bar flush with the rail's left edge when current;
/// the 200 × 40 plate at x 6 in the tile's states (pressed, current, hovered; focus ring); the 32 pt avatar; the name
/// (13 medium, semibold when current) over the second line (`ProjectRailRowDetail`, 11 secondary), both truncating at
/// the tail before the trailing glyphs; then the status glyphs 6 pt apart: dirty dot, terminal, Claude sparkle. No
/// corner badges on the avatar here.
struct ProjectRailRowContent: View {
    let item: ProjectRailItem
    let isCurrent: Bool
    let isHovered: Bool
    let isPressed: Bool
    let isFocused: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            ProjectRailAvatarView(initials: item.initials, avatar: item.avatar, size: Layout.projectRailAvatarSize)
                .padding(.leading, Layout.projectRailRowAvatarInset)
            texts
                .padding(.leading, Layout.projectRailRowAvatarGap)
                .frame(maxWidth: .infinity, alignment: .leading)
            ProjectRailRowGlyphs(item: item)
                .padding(.leading, Layout.projectRailRowGlyphsGap)
                .padding(.trailing, Layout.projectRailRowTrailingPadding)
        }
        .frame(width: Layout.projectRailRowPlateWidth, height: Layout.projectRailTileHeight)
        .background(plate ?? palette.clear, in: plateShape)
        .overlay {
            if isFocused {
                plateShape.strokeBorder(palette.accent, lineWidth: Layout.projectRailFocusRingWidth)
            }
        }
        .frame(width: Layout.projectRailExpandedWidth, height: Layout.projectRailTileHeight)
        .overlay(alignment: .leading) {
            if isCurrent {
                ProjectRailActiveBar()
            }
        }
        .contentShape(Rectangle())
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: item.name)
                .font(isCurrent ? Typography.railRowNameCurrent : Typography.railRowName)
                .foregroundStyle(palette.label)
            Text(verbatim: ProjectRailRowDetail.text(for: item))
                .font(Typography.railRowDetail)
                .foregroundStyle(palette.secondaryLabel)
        }
        .lineLimit(1)
        .truncationMode(.tail)
    }

    /// The plate's fill, or `nil` for none: pressed, then current, then hovered (as the collapsed tile).
    private var plate: Color? {
        if isPressed {
            return palette.selectionUnfocused
        }
        if isCurrent {
            return palette.railActive
        }
        return isHovered ? palette.railHover : nil
    }

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.projectRailPlateRadius, style: .continuous)
    }
}
