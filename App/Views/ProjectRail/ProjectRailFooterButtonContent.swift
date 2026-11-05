import SwiftUI

/// A footer control's drawing on the glass plates (`ProjectRailPlate`: `PressedFill` pressed, `HoverFill` hovered,
/// none otherwise). Collapsed: its 16 pt `SecondaryLabel` glyph in a 32 × 32 button, radius 9 (spec §2, §5).
/// Expanded: its row label (`ProjectRailFooterRowLabel`) in a 200 × 30 plate, radius 9.
struct ProjectRailFooterButtonContent<Label: View>: View {
    let isHovered: Bool
    let isPressed: Bool
    var isExpanded = false
    @ViewBuilder let label: Label
    @Environment(\.palette) private var palette

    private var plate: ProjectRailPlate {
        .resolve(isCurrent: false, isHovered: isHovered, isPressed: isPressed)
    }

    var body: some View {
        if isExpanded {
            label
                .frame(width: Layout.projectRailRowPlateWidth, height: Layout.projectRailFooterRowHeight)
                .background { ProjectRailPlateView(plate: plate, shape: plateShape) }
                .contentShape(Rectangle())
        } else {
            label
                .font(Typography.railFooterGlyph)
                .foregroundStyle(palette.secondaryLabel)
                .dimmedWhenInactive(.chromeGlyph)
                .frame(width: Layout.projectRailFooterButtonSize, height: Layout.projectRailFooterButtonSize)
                .background { ProjectRailPlateView(plate: plate, shape: plateShape) }
                .contentShape(Rectangle())
        }
    }

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.railButton, style: .continuous)
    }
}
