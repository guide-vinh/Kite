import SwiftUI

/// The amend confirmation (git spec §6, G04): Quick Open's level-3 card, 440 wide, centred, with a hidden query field
/// that takes the keyboard, as on the discard card: esc cancels, ⌘↩ confirms, ↩ does nothing.
struct GitAmendOverlay: View {
    let viewModel: CommitViewModel
    let card: GitAmendCard
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        GeometryReader { proxy in
            let placement = placement(in: proxy.size)
            QuickOpenCard(
                accessibilityLabel: card.title(locale: locale), placement: placement, dismiss: viewModel.cancelAmend
            ) {
                keyField
                GitAmendCardContent(
                    card: card, room: placement.maxHeight, cancel: viewModel.cancelAmend,
                    confirm: viewModel.confirmAmend
                )
            }
        }
        .ignoresSafeArea()
    }

    private var keyField: some View {
        QuickOpenField(
            viewModel: viewModel,
            placeholder: "",
            accessibilityLabel: card.title(locale: locale),
            installFocusRestorer: { viewModel.restoreFocus = $0 },
            claimsCommandDelete: true
        )
        .frame(height: 0)
        .opacity(0)
        .clipped()
        .accessibilityHidden(true)
    }

    private func placement(in window: CGSize) -> PopupCardPlacement {
        GitDiscardCardGeometry(
            window: window,
            preferredWidth: scale.length(Layout.amendCardWidth),
            top: Layout.popupTopFromWindowTop,
            edgeMargin: scale.length(Layout.branchPopupEdgeMargin)
        ).placement
    }
}
