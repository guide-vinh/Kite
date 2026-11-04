import SwiftUI

/// A footer button's drawing: its 16 pt `SecondaryLabel` glyph in a 32 × 32 hit area, on the tiles' plate colours
/// (`SelectionUnfocused` pressed, `RailHover` hovered, none otherwise) with the tiles' plate radius scaled to 32 pt.
struct ProjectRailFooterButtonContent<Label: View>: View {
    let isHovered: Bool
    let isPressed: Bool
    @ViewBuilder let label: Label
    @Environment(\.palette) private var palette

    private var plate: Color {
        if isPressed {
            return palette.selectionUnfocused
        }
        return isHovered ? palette.railHover : palette.clear
    }

    var body: some View {
        label
            .font(Typography.railFooterGlyph)
            .foregroundStyle(palette.secondaryLabel)
            .frame(width: Layout.projectRailFooterButtonSize, height: Layout.projectRailFooterButtonSize)
            .background(
                plate,
                in: RoundedRectangle(cornerRadius: Layout.projectRailFooterPlateRadius, style: .continuous)
            )
            .contentShape(Rectangle())
    }
}
