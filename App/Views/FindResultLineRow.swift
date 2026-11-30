import CoreKit
import SwiftUI

/// One matching line in the Find in Files results: the line number, then the line's snippet (`SearchSnippet`: long
/// lines cut around the first match) in SF Mono, with every match a search hit (Floating Glass spec §9: `SunText`
/// semibold on `SunFill`; plain white on the selected row). The selected (last
/// clicked) line has the selection fill. VoiceOver reads "Line n: <text>" as a button.
struct FindResultLineRow: View {
    let match: ContentSearchMatch
    let isSelected: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.locale) private var locale

    var body: some View {
        let snippet = SearchSnippet(line: match.lineText, ranges: match.matchRanges)
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.rowInnerSpacing)) {
            Text(verbatim: String(match.line)) // A line number, not a count: no grouping separators.
                .font(typography.lineNumber)
                .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                .frame(width: scale.length(Layout.findLineNumberWidth), alignment: .trailing)
            Text(HighlightedText.attributed(snippet.text, utf16Ranges: snippet.ranges, highlight: highlight))
                .font(typography.secondary.monospaced())
                .foregroundStyle(isSelected ? palette.onSelection : palette.label)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
        }
        .padding(.leading, scale.length(Layout.spacingXSmall))
        .padding(.trailing, scale.length(Layout.spacingLarge))
        .frame(height: typography.findResultRowHeight)
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: Layout.insetCornerRadius)
                    .fill(palette.selectionFill)
                    .padding(.horizontal, Layout.selectionHorizontalInset)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: SearchText.lineLabel(
            line: match.line, text: snippet.text, bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )))
        .accessibilityAddTraits(.isButton)
    }

    private var highlight: AttributeContainer {
        var container = AttributeContainer()
        container.backgroundColor = isSelected ? palette.clear : palette.sunFill
        if !isSelected {
            container.foregroundColor = palette.sunText
        }
        container.font = typography.secondary.monospaced().weight(.semibold)
        return container
    }
}
