import SwiftUI

/// The sessions board's rows (G3), in both forms: every agent tab of every open project in the shared snapshot's order
/// (`SessionsBoardViewModel.rows`: the ones that need the user first), each a `SessionsBoardRowView`; or the empty
/// state. While on screen it tells the board it is visible (`boardAppeared()` / `boardDisappeared()`), so the clock
/// ticks and the agent tabs' facts are read.
struct SessionsBoardList: View {
    let board: SessionsBoardViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let rows = board.rows
        Group {
            if rows.isEmpty {
                empty
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(rows) { row in
                            SessionsBoardRowView(
                                row: row, now: board.now, canReview: board.canReview(row),
                                onOpen: { board.open(row) }, onReview: { board.review(row) }
                            )
                        }
                    }
                    .padding(.vertical, scale.length(Layout.sessionsBoardListInset))
                }
            }
        }
        .onAppear(perform: board.boardAppeared)
        .onDisappear(perform: board.boardDisappeared)
    }

    private var empty: some View {
        Text(verbatim: SessionsBoardText.empty(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
            .uiFont(Typography.sessionsBoardEmpty)
            .foregroundStyle(palette.secondaryLabel)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(maxWidth: .infinity, minHeight: scale.length(Layout.sessionsBoardEmptyHeight))
    }
}
