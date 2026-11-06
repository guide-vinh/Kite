import SwiftUI

/// The warning badge on a missing folder's avatar, as `RecentProjectRowView`'s; on the selected plate the glyph is
/// `OnSelection` and the disc `SelectionFill`, so it still reads as a cut-out (project switcher spec §2).
struct ProjectSwitcherMissingBadge: View {
    let isSelected: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Image(systemName: SymbolName.missingMarker)
            .uiFont(Typography.missingBadge)
            .foregroundStyle(isSelected ? palette.onSelection : palette.sunText)
            .frame(width: scale.length(Layout.missingBadgeSize), height: scale.length(Layout.missingBadgeSize))
            .background(isSelected ? palette.selectionFill : palette.contentBackground, in: Circle())
            .accessibilityHidden(true)
    }
}
