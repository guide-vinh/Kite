import SwiftUI

/// The discard card (git spec §5): Quick Open's level-3 card, 440 wide, centred. A hidden query field takes the
/// keyboard,
/// as in the branch popup, so the Changes list behind the card gets no key: esc and ↩ reach the view model through it,
/// and both cancel. The destructive button is reached only by the pointer or VoiceOver.
struct GitDiscardOverlay: View {
    let viewModel: GitChangesViewModel
    let card: GitDiscardCard
    @Environment(\.uiScale) private var scale

    var body: some View {
        GeometryReader { proxy in
            let placement = placement(in: proxy.size)
            QuickOpenCard(
                accessibilityLabel: card.title,
                placement: placement,
                dismiss: viewModel.cancelDiscard
            ) {
                keyField
                GitDiscardCardContent(
                    card: card, room: placement.maxHeight, cancel: viewModel.cancelDiscard,
                    confirm: viewModel.confirmDiscard
                )
            }
        }
        .ignoresSafeArea()
    }

    private var keyField: some View {
        QuickOpenField(
            viewModel: viewModel,
            placeholder: "",
            accessibilityLabel: card.title,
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
            preferredWidth: scale.length(Layout.discardCardWidth),
            top: Layout.popupTopFromWindowTop,
            edgeMargin: scale.length(Layout.branchPopupEdgeMargin)
        ).placement
    }
}
