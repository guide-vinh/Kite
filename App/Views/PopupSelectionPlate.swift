import SwiftUI

/// The selected row's plate in a popup card (Floating Glass spec §9 "Popup result row 36 r8"): `SelectionFill`,
/// radius `Layout.Radius.group`, inset `Layout.popupRowInset` from the card's sides; nothing when not selected.
struct PopupSelectionPlate: View {
    let isSelected: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
                .fill(palette.selectionFill)
                .padding(.horizontal, scale.length(Layout.popupRowInset))
        }
    }
}
