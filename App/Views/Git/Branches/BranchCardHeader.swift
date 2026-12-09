import SwiftUI

/// A switch card's title row (G04): the glyph on a `CardBackground` plate, then the title in 14 semibold. A long branch
/// name truncates in the middle; the tooltip and the accessibility label keep the whole title.
struct BranchCardHeader: View {
    let symbol: String
    let tint: Color
    let title: String
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.branchCardTitleGap)) {
            Image(systemName: symbol)
                .uiFont(Typography.branchCardGlyph)
                .foregroundStyle(tint)
                .frame(
                    width: scale.length(Layout.branchCardPlateSize),
                    height: scale.length(Layout.branchCardPlateSize)
                )
                .background(
                    palette.cardBackground,
                    in: RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
                )
                .accessibilityHidden(true)
            Text(verbatim: title)
                .uiFont(Typography.branchCardTitle)
                .foregroundStyle(palette.label)
                .lineLimit(2)
                .truncationMode(.middle)
                .help(Text(verbatim: title))
                .accessibilityLabel(Text(verbatim: title))
                .accessibilityAddTraits(.isHeader)
        }
    }
}
