import SwiftUI

/// The discard card's inside (git spec §5, G04): the `trash` plate and the title, the file list in the strip for
/// several files, the sentence that says exactly what is lost, Cancel and the destructive button. The file list, or the
/// sentence of a single file with a long path, gets what the other parts leave of `room`: the buttons always show.
struct GitDiscardCardContent: View {
    let card: GitDiscardCard
    /// The tallest the card may be (`PopupGeometry.room`).
    let room: CGFloat
    let cancel: () -> Void
    let confirm: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @State private var fit = PopupCardFit()

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.branchCardSpacing)) {
            BranchCardHeader(
                symbol: SymbolName.changeDiscardCard,
                tint: palette.asset(.statusDeletedText),
                title: card.title
            )
            if card.files.isEmpty {
                PopupCardScroller(maxHeight: maxListHeight, onHeightChange: { fit.list = $0 }) {
                    message.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                strip
                message.fixedSize(horizontal: false, vertical: true)
            }
            BranchCardButtons(cancel: cancel) {
                Button(action: confirm) {
                    Text(verbatim: card.action)
                }
                .buttonStyle(DestructiveButtonStyle())
            }
        }
        .padding(scale.length(Layout.branchCardPadding))
        .popupHeightChange { fit.content = $0 }
    }

    private var message: some View {
        Text(verbatim: card.message)
            .uiFont(Typography.branchCardBody)
            .foregroundStyle(palette.secondaryLabel)
    }

    private var maxListHeight: CGFloat {
        fit.listMaxHeight(room: room)
    }

    private var strip: some View {
        VStack(alignment: .leading, spacing: 0) {
            PopupCardScroller(
                maxHeight: min(scale.length(Layout.branchConflictRowHeight) * visibleRows, maxListHeight),
                onHeightChange: { fit.list = $0 }
            ) {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { BranchConflictRowView(row: $0) }
                }
            }
            if let more = card.moreFiles {
                Text(verbatim: more)
                    .uiFont(Typography.branchRowDetail)
                    .foregroundStyle(palette.secondaryLabel)
                    .frame(height: scale.length(Layout.branchConflictRowHeight))
            }
        }
        .padding(scale.length(Layout.branchStripPadding))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            palette.errorBannerBackground,
            in: RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        )
    }

    private var rows: [BranchConflictRow] {
        card.files.map {
            BranchConflictRow(path: $0.path, fileName: $0.baseName, directory: $0.directory, status: $0.status)
        }
    }

    private var visibleRows: CGFloat {
        CGFloat(min(card.files.count, Limits.switchConflictRows))
    }
}
