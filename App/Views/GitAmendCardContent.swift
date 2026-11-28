import SwiftUI

/// The amend card's inside (G04): the plate in `SunText` and the title, the sentence naming the commit being replaced,
/// Cancel and Amend with its ⌘↩ cap. A long subject scrolls within `room`, so the buttons always show.
struct GitAmendCardContent: View {
    let card: GitAmendCard
    /// The tallest the card may be (`PopupGeometry.room`).
    let room: CGFloat
    let cancel: () -> Void
    let confirm: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale
    @State private var fit = PopupCardFit()

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.branchCardSpacing)) {
            BranchCardHeader(symbol: SymbolName.commitAmend, tint: palette.sunText, title: card.title(locale: locale))
            PopupCardScroller(maxHeight: fit.listMaxHeight(room: room), onHeightChange: { fit.list = $0 }) {
                Text(verbatim: card.message(locale: locale))
                    .uiFont(Typography.branchCardBody)
                    .foregroundStyle(palette.secondaryLabel)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            BranchCardButtons(cancel: cancel) {
                Button(action: confirm) {
                    HStack(spacing: scale.length(Layout.branchCardKeyCapGap)) {
                        Text("git.commit.amend", tableName: "Git")
                        if let shortcut = keymap.shortcut(for: .commit) {
                            CommitKeyCapView(shortcut: shortcut)
                        }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .commitControlProbe(.cardAmend)
            }
        }
        .padding(scale.length(Layout.branchCardPadding))
        .popupHeightChange { fit.content = $0 }
    }
}
