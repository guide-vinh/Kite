import SwiftUI

/// The accent insertion line at a drag's drop slot (spec §2 "Dragging"): 32 × 2 centred on the collapsed rail; in the
/// expanded rail as wide as a row's plate less `Layout.projectRailInsertionLinePadding` on each side.
struct ProjectRailInsertionLine: View {
    let isExpanded: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    private var width: CGFloat {
        isExpanded
            ? scale.length(Layout.projectRailRowPlateWidth) - 2 * scale.length(Layout.projectRailInsertionLinePadding)
            : Layout.projectRailInsertionLineSize.width
    }

    var body: some View {
        RoundedRectangle(cornerRadius: Layout.projectRailInsertionLineRadius)
            .fill(palette.accent)
            .frame(width: width, height: Layout.projectRailInsertionLineSize.height)
            .accessibilityHidden(true)
    }
}
