import SwiftUI

/// The query row at the top of a popup card (Floating Glass spec §2 "Popups"): 50 pt high, a 17 pt `symbol` glyph in
/// `SecondaryLabel`, the field (17 pt text), then `trailing` (Find's option toggles) and the "esc" key cap, which
/// closes the card. A hairline separates it from what follows.
struct PopupFieldRow<Field: View, Trailing: View>: View {
    let symbol: String
    /// The row's height and glyph (the branch popup's are smaller, git spec §2).
    var height: ScalableLength = Layout.quickOpenFieldHeight
    var glyph: FontToken = Typography.popupFieldGlyph
    @ViewBuilder let field: Field
    @ViewBuilder var trailing: Trailing
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: scale.length(Layout.spacingMedium)) {
                Image(systemName: symbol)
                    .uiFont(glyph)
                    .foregroundStyle(palette.secondaryLabel)
                    .accessibilityHidden(true)
                field
                trailing
                KeyCapView(text: Shortcut(key: KeyEquivalent.escape.character, modifiers: []).displayText())
            }
            .padding(.horizontal, scale.length(Layout.spacingXLarge))
            .frame(height: scale.length(height))
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.hairlineWidth)
        }
    }
}

extension PopupFieldRow where Trailing == EmptyView {
    init(
        symbol: String,
        height: ScalableLength = Layout.quickOpenFieldHeight,
        glyph: FontToken = Typography.popupFieldGlyph,
        @ViewBuilder field: () -> Field
    ) {
        self.symbol = symbol
        self.height = height
        self.glyph = glyph
        self.field = field()
        trailing = EmptyView()
    }
}
