import SwiftUI

/// The sessions board as a card over the window (G3, form B prototype), in the Quick Open card (`QuickOpenCard`, its
/// scrim and placement): a title row, then the board's rows (`SessionsBoardList`) up to
/// `Layout.sessionsBoardCardListMaxHeight`, past which they scroll. Esc or a click outside dismisses it.
struct SessionsBoardOverlay: View {
    let board: SessionsBoardViewModel
    let card: SessionsBoardCardViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    private var title: String {
        SessionsBoardText.title(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    var body: some View {
        QuickOpenCard(accessibilityLabel: title, dismiss: card.dismiss) {
            Text(verbatim: title)
                .uiFont(Typography.sessionsBoardTitle)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .padding(.horizontal, scale.length(Layout.popupRowContentInset))
                .frame(
                    maxWidth: .infinity, minHeight: scale.length(Layout.sessionsBoardCardTitleHeight),
                    alignment: .leading
                )
                .accessibilityAddTraits(.isHeader)
            Divider()
            SessionsBoardList(board: board)
                .frame(height: board.rows.isEmpty ? nil : scale.length(Layout.sessionsBoardCardListMaxHeight))
        }
        .onKeyPress(.escape) {
            card.dismiss()
            return .handled
        }
    }
}
