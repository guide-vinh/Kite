import SwiftUI

/// An expanded footer row's label (render 03): the 16 pt secondary glyph, the 13 pt label, and a trailing 12 pt
/// secondary text (the shortcut, "⌘O") or glyph (the Recent Projects chevron).
struct ProjectRailFooterRowLabel: View {
    /// What the row shows on its trailing edge.
    enum Trailing {
        case text(String)
        case symbol(String)
    }

    let symbol: String
    let title: Text
    let trailing: Trailing?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: symbol)
                .uiFont(Typography.railFooterGlyph)
                .foregroundStyle(palette.secondaryLabel)
                .dimmedWhenInactive(.chromeGlyph)
                .frame(width: scale.length(Layout.projectRailFooterGlyphSize))
            title
                .uiFont(Typography.railFooterLabel)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .padding(.leading, scale.length(Layout.projectRailFooterRowGlyphGap))
            Spacer(minLength: scale.length(Layout.projectRailFooterRowGlyphGap))
            trailingView
                .uiFont(Typography.railFooterTrailing)
                .foregroundStyle(palette.secondaryLabel)
        }
        .padding(.horizontal, scale.length(Layout.projectRailFooterRowPadding))
    }

    @ViewBuilder private var trailingView: some View {
        switch trailing {
        case let .text(text):
            Text(verbatim: text)
        case let .symbol(name):
            Image(systemName: name)
        case nil:
            EmptyView()
        }
    }
}
