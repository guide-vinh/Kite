import SwiftUI

/// One action or Settings row of Search Everywhere: an icon, the title with its matched characters bold in the accent
/// text colour (white on the selected row), the menu or Settings tab it belongs to (secondary) and, for an action, its
/// key equivalent at the trailing edge. Same metrics as Quick Open's file rows.
///
/// A disabled action (UX2-31) is not faded as a whole: its icon, title, menu and key take the disabled text colour
/// and an "Unavailable" hint (secondary) leads the trailing edge. Selected, every part is drawn at full contrast on the
/// selection, the hint included, so the selected row always reads.
struct SearchEverywhereRowView: View {
    let symbol: String
    let title: String
    let highlights: [Range<Int>]
    let detail: String
    let shortcut: String?
    let isEnabled: Bool
    let isSelected: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            PopupIconPlate(isSelected: isSelected) {
                Image(systemName: symbol)
                    .uiFont(Typography.popupRowIcon)
                    .foregroundStyle(isSelected ? palette.onSelection : dimmable(palette.secondaryLabel))
                    .accessibilityHidden(true)
            }
            Text(HighlightedText.attributed(title, utf16Ranges: highlights, highlight: highlight))
                .uiFont(Typography.popupRowTitle)
                .foregroundStyle(isSelected ? palette.onSelection : dimmable(palette.label))
                .lineLimit(1)
                .layoutPriority(1)
            Text(verbatim: detail)
                .uiFont(Typography.popupRowDetail)
                .foregroundStyle(isSelected ? palette.onSelection : dimmable(palette.secondaryLabel))
                .lineLimit(1)
            Spacer(minLength: scale.length(Layout.spacingMedium))
            if !isEnabled {
                Text("searchEverywhere.row.unavailable", tableName: "Search")
                    .uiFont(Typography.popupRowDetail)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                    .lineLimit(1)
                    .fixedSize()
            }
            if let shortcut {
                Text(verbatim: shortcut)
                    .uiFont(Typography.callout)
                    .foregroundStyle(isSelected ? palette.onSelection : dimmable(palette.secondaryLabel))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .frame(height: scale.length(Layout.quickOpenRowHeight))
        .background {
            PopupSelectionPlate(isSelected: isSelected)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("searchEverywhere.row.label \(title) \(detail)", tableName: "Search"))
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// `color` for an enabled row, the disabled text colour for a disabled one (unselected).
    private func dimmable(_ color: Color) -> Color {
        isEnabled ? color : palette.disabledLabel
    }

    /// The key, or "Unavailable" for a disabled action (its key does nothing now either).
    private var accessibilityValue: Text {
        isEnabled ? Text(verbatim: shortcut ?? "") : Text("searchEverywhere.row.unavailable", tableName: "Search")
    }

    private var highlight: AttributeContainer {
        var container = AttributeContainer()
        container.font = scale.font(Typography.popupRowTitle).bold()
        container.foregroundColor = isSelected ? palette.onSelection : dimmable(palette.accentText)
        return container
    }
}
