import SwiftUI

/// A footer control's drawing on the tiles' plate colours (`SelectionUnfocused` pressed, `RailHover` hovered, none
/// otherwise). Collapsed: its 16 pt `SecondaryLabel` glyph in a 32 × 32 hit area, plate radius scaled to 32 pt.
/// Expanded: its row label (`ProjectRailFooterRowLabel`) in a 200 × 30 plate, radius scaled to 30 pt.
struct ProjectRailFooterButtonContent<Label: View>: View {
    let isHovered: Bool
    let isPressed: Bool
    var isExpanded = false
    @ViewBuilder let label: Label
    @Environment(\.palette) private var palette

    private var plate: Color {
        if isPressed {
            return palette.selectionUnfocused
        }
        return isHovered ? palette.railHover : palette.clear
    }

    var body: some View {
        if isExpanded {
            label
                .frame(width: Layout.projectRailRowPlateWidth, height: Layout.projectRailFooterRowHeight)
                .background(plate, in: plateShape(radius: Layout.projectRailFooterRowPlateRadius))
                .contentShape(Rectangle())
        } else {
            label
                .font(Typography.railFooterGlyph)
                .foregroundStyle(palette.secondaryLabel)
                .frame(width: Layout.projectRailFooterButtonSize, height: Layout.projectRailFooterButtonSize)
                .background(plate, in: plateShape(radius: Layout.projectRailFooterPlateRadius))
                .contentShape(Rectangle())
        }
    }

    private func plateShape(radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}
