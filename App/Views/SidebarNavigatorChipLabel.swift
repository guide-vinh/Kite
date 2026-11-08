import SwiftUI

/// A navigator chip's content: the glyph (`AccentColor` when selected, else `SecondaryLabel`), the label (12.5,
/// semibold `Label` when selected, else medium `SecondaryLabel`) and, for Changes, the count badge.
struct SidebarNavigatorChipLabel: View {
    let item: SidebarNavigatorItem
    let isSelected: Bool
    let badge: String?
    var isCompact = false

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.navigatorChipInnerGap)) {
            Image(systemName: item.symbolName(selected: isSelected))
                .uiFont(Typography.navigatorGlyph)
                .foregroundStyle(isSelected ? palette.accent : palette.secondaryLabel)
                .dimmedWhenInactive(.chromeGlyph)
            Text(verbatim: title)
                .uiFont(Typography.navigatorLabel(selected: isSelected))
                .foregroundStyle(isSelected ? palette.label : palette.secondaryLabel)
                .lineLimit(1)
            if let badge {
                CountBadgeView(text: badge, isCompact: isCompact)
            }
        }
        .fixedSize()
    }

    private var title: String {
        switch item {
        case .files: String(localized: "sidebar.tab.files", table: "Workspace", locale: locale)
        case .changes: String(localized: "sidebar.tab.changes", table: "Workspace", locale: locale)
        }
    }
}
