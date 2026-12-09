import SwiftUI

/// A popup result row's icon plate (Floating Glass spec §9): `content` centred on a 24 pt `CardBackground` plate,
/// radius `Layout.Radius.row`; white @ 0.20 on the selected row.
struct PopupIconPlate<Content: View>: View {
    let isSelected: Bool
    @ViewBuilder let content: Content
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        content
            .frame(width: scale.length(Layout.popupIconPlateSize), height: scale.length(Layout.popupIconPlateSize))
            .background(
                isSelected ? palette.onSelection.opacity(Layout.popupSelectedPlateOpacity) : palette.cardBackground,
                in: RoundedRectangle(cornerRadius: Layout.Radius.row, style: .continuous)
            )
    }
}
